use crate::domain::{
    self, Booking, BookingRequest, BookingSeriesRequest, BookingStatus, DomainError, Timestamp,
};
use serde::{Deserialize, Serialize};
use std::{
    fs,
    io::{self, Write},
    path::{Path, PathBuf},
};

#[derive(Serialize, Deserialize)]
struct Snapshot {
    version: u32,
    bookings: Vec<Booking>,
}

pub struct Store {
    path: Option<PathBuf>,
    bookings: Vec<Booking>,
}

pub enum CreateError {
    Validation(DomainError),
    Conflict(&'static str),
    Storage(io::Error),
}

impl Store {
    /// A missing path selects memory only. A configured file must be a valid snapshot.
    pub fn open(path: Option<PathBuf>) -> io::Result<Self> {
        let bookings = match path.as_deref() {
            Some(path) if path.exists() => {
                let snapshot: Snapshot =
                    serde_json::from_reader(fs::File::open(path)?).map_err(io::Error::other)?;
                if snapshot.version != 1
                    || snapshot
                        .bookings
                        .iter()
                        .enumerate()
                        .any(|(index, booking)| booking.id != index as u64 + 1)
                {
                    return Err(io::Error::new(
                        io::ErrorKind::InvalidData,
                        "unsupported or invalid booking snapshot",
                    ));
                }
                snapshot.bookings
            }
            _ => Vec::new(),
        };
        Ok(Self { path, bookings })
    }

    pub fn bookings(&self) -> &[Booking] {
        &self.bookings
    }

    pub fn cancel(&mut self, id: u64) -> io::Result<Option<Booking>> {
        let Some(index) = self.bookings.iter().position(|booking| booking.id == id) else {
            return Ok(None);
        };
        if self.bookings[index].status == BookingStatus::Cancelled {
            return Ok(Some(self.bookings[index].clone()));
        }
        let mut next = self.bookings.clone();
        next[index].status = BookingStatus::Cancelled;
        if let Some(path) = &self.path {
            write_snapshot(path, next.clone())?;
        }
        let cancelled = next[index].clone();
        self.bookings = next;
        Ok(Some(cancelled))
    }

    pub fn create(
        &mut self,
        request: BookingRequest,
        now: Timestamp,
    ) -> Result<(Booking, bool), CreateError> {
        let (mut visits, created) = self.create_visits(vec![request], now)?;
        Ok((visits.pop().expect("one single booking"), created))
    }

    pub fn create_series(
        &mut self,
        request: BookingSeriesRequest,
        now: Timestamp,
    ) -> Result<(Vec<Booking>, bool), CreateError> {
        let visits = request.visits().map_err(CreateError::Validation)?;
        self.create_visits(visits, now)
    }

    // All visits in a submission share one retry key, address and set of services.
    fn create_visits(
        &mut self,
        requests: Vec<BookingRequest>,
        now: Timestamp,
    ) -> Result<(Vec<Booking>, bool), CreateError> {
        let first = &requests[0];
        let existing: Vec<_> = self
            .bookings
            .iter()
            .filter(|booking| booking.request.client_request_id == first.client_request_id)
            .collect();
        if !existing.is_empty() {
            return if existing.iter().map(|b| &b.request).eq(&requests) {
                Ok((existing.into_iter().cloned().collect(), false))
            } else {
                Err(CreateError::Conflict(
                    "client_request_id was already used for a different request.",
                ))
            };
        }
        let quote = domain::validate_request(first).map_err(CreateError::Validation)?;
        let mut visits = Vec::with_capacity(requests.len());
        for request in requests {
            let start = request.start_at;
            if !domain::is_available(start, quote.duration_minutes, now, &self.bookings)
                || !domain::is_available(start, quote.duration_minutes, now, &visits)
            {
                return Err(CreateError::Conflict(
                    "The requested sample slot is unavailable.",
                ));
            }
            visits.push(Booking {
                id: (self.bookings.len() + visits.len()) as u64 + 1,
                status: BookingStatus::LocalPending,
                request,
                items: quote.items.clone(),
                total_inr: quote.total_inr,
                duration_minutes: quote.duration_minutes,
            });
        }
        if let Some(path) = &self.path {
            let mut next = self.bookings.clone();
            next.extend_from_slice(&visits);
            write_snapshot(path, next).map_err(CreateError::Storage)?;
        }
        self.bookings.extend_from_slice(&visits);
        Ok((visits, true))
    }
}

fn write_snapshot(path: &Path, bookings: Vec<Booking>) -> io::Result<()> {
    let parent = path
        .parent()
        .filter(|parent| !parent.as_os_str().is_empty())
        .unwrap_or(Path::new("."));
    fs::create_dir_all(parent)?;
    let mut temp = tempfile::NamedTempFile::new_in(parent)?;
    serde_json::to_writer_pretty(
        &mut temp,
        &Snapshot {
            version: 1,
            bookings,
        },
    )
    .map_err(io::Error::other)?;
    temp.write_all(b"\n")?;
    temp.as_file().sync_all()?;
    temp.persist(path).map_err(|error| error.error)?;
    Ok(())
}
