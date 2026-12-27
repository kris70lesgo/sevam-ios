use crate::catalog;
use chrono::{DateTime, FixedOffset, NaiveDate, NaiveTime, TimeZone};
use serde::{Deserialize, Serialize};

pub fn india_offset() -> FixedOffset {
    FixedOffset::east_opt(5 * 3600 + 30 * 60).expect("valid India offset")
}

pub type Timestamp = DateTime<FixedOffset>;

#[derive(Debug, Clone, Deserialize, Serialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub struct BookingItem {
    pub service_id: u16,
    pub minutes: u16,
    pub quantity: u16,
}

#[derive(Debug, Clone, Deserialize, Serialize, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub struct BookingRequest {
    pub client_request_id: String,
    pub start_at: Timestamp,
    pub address: String,
    pub items: Vec<BookingItem>,
}

#[derive(Debug, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct BookingSeriesRequest {
    pub client_request_id: String,
    pub starts_at: Vec<Timestamp>,
    pub address: String,
    pub items: Vec<BookingItem>,
}

impl BookingSeriesRequest {
    pub fn visits(self) -> Result<Vec<BookingRequest>, DomainError> {
        if !(2..=7).contains(&self.starts_at.len()) {
            return Err(DomainError::invalid("Provide 2 to 7 start times."));
        }
        Ok(self
            .starts_at
            .into_iter()
            .map(|start_at| BookingRequest {
                client_request_id: self.client_request_id.clone(),
                start_at,
                address: self.address.clone(),
                items: self.items.clone(),
            })
            .collect())
    }
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct PricedItem {
    pub service_id: u16,
    pub minutes: u16,
    pub quantity: u16,
    pub unit_price_inr: u32,
    pub line_total_inr: u32,
}

#[derive(Debug, Clone, Deserialize, Serialize, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum BookingStatus {
    LocalPending,
    Cancelled,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct Booking {
    pub id: u64,
    pub status: BookingStatus,
    pub request: BookingRequest,
    pub items: Vec<PricedItem>,
    pub total_inr: u32,
    pub duration_minutes: u16,
}

#[derive(Debug, Clone)]
pub struct DomainError {
    pub code: &'static str,
    pub message: String,
}

impl DomainError {
    fn invalid(message: impl Into<String>) -> Self {
        Self {
            code: "invalid_request",
            message: message.into(),
        }
    }
}

pub struct Quote {
    pub items: Vec<PricedItem>,
    pub total_inr: u32,
    pub duration_minutes: u16,
}

pub fn quote(items: &[BookingItem]) -> Result<Quote, DomainError> {
    if items.is_empty() || items.len() > catalog::SERVICES.len() {
        return Err(DomainError::invalid(
            "Provide at least one item and at most one per service.",
        ));
    }
    let mut priced = Vec::with_capacity(items.len());
    let mut seen = std::collections::HashSet::new();
    let mut total = 0u32;
    let mut duration = 0u16;
    for item in items {
        if !seen.insert(item.service_id) {
            return Err(DomainError::invalid("Each service may appear only once."));
        }
        if !(1..=10).contains(&item.quantity) {
            return Err(DomainError::invalid("Quantity must be between 1 and 10."));
        }
        let service = catalog::find(item.service_id).ok_or_else(|| {
            DomainError::invalid(format!("Unknown service ID {}.", item.service_id))
        })?;
        let option = service
            .durations
            .iter()
            .find(|option| option.minutes == item.minutes)
            .ok_or_else(|| {
                DomainError::invalid(format!(
                    "Unsupported duration for service {}.",
                    item.service_id
                ))
            })?;
        let line_total = option
            .price_inr
            .checked_mul(u32::from(item.quantity))
            .ok_or_else(|| DomainError::invalid("Price exceeds supported limits."))?;
        total = total
            .checked_add(line_total)
            .ok_or_else(|| DomainError::invalid("Price exceeds supported limits."))?;
        duration = duration
            .checked_add(
                item.minutes
                    .checked_mul(item.quantity)
                    .ok_or_else(|| DomainError::invalid("Duration exceeds supported limits."))?,
            )
            .ok_or_else(|| DomainError::invalid("Duration exceeds supported limits."))?;
        if duration > 1440 {
            return Err(DomainError::invalid(
                "A local booking cannot exceed 24 hours.",
            ));
        }
        priced.push(PricedItem {
            service_id: item.service_id,
            minutes: item.minutes,
            quantity: item.quantity,
            unit_price_inr: option.price_inr,
            line_total_inr: line_total,
        });
    }
    Ok(Quote {
        items: priced,
        total_inr: total,
        duration_minutes: duration,
    })
}

pub fn validate_request(request: &BookingRequest) -> Result<Quote, DomainError> {
    if request.client_request_id.trim().is_empty() || request.client_request_id.len() > 128 {
        return Err(DomainError::invalid(
            "client_request_id must contain 1 to 128 bytes.",
        ));
    }
    if request.address.trim().is_empty() || request.address.len() > 500 {
        return Err(DomainError::invalid("address must contain 1 to 500 bytes."));
    }
    quote(&request.items)
}

pub fn validate_date(date: NaiveDate, now: Timestamp) -> Result<(), DomainError> {
    let today = now.with_timezone(&india_offset()).date_naive();
    let last = today
        .checked_add_days(chrono::Days::new(6))
        .expect("valid date");
    if date < today || date > last {
        return Err(DomainError::invalid(
            "Date must be within the next seven local calendar days.",
        ));
    }
    Ok(())
}

pub fn sample_starts(date: NaiveDate) -> Vec<Timestamp> {
    (0..=8)
        .map(|index| {
            let minutes = 12 * 60 + index * 30;
            let time =
                NaiveTime::from_hms_opt(minutes / 60, minutes % 60, 0).expect("valid sample time");
            india_offset()
                .from_local_datetime(&date.and_time(time))
                .single()
                .expect("fixed offset")
        })
        .collect()
}

pub fn is_available(start: Timestamp, minutes: u16, now: Timestamp, bookings: &[Booking]) -> bool {
    if minutes == 0 || minutes > 1440 || start <= now {
        return false;
    }
    let local = start.with_timezone(&india_offset());
    if validate_date(local.date_naive(), now).is_err()
        || !sample_starts(local.date_naive()).contains(&local)
    {
        return false;
    }
    let end = start + chrono::Duration::minutes(i64::from(minutes));
    !bookings.iter().any(|booking| {
        if booking.status == BookingStatus::Cancelled {
            return false;
        }
        let existing_start = booking.request.start_at;
        let existing_end =
            existing_start + chrono::Duration::minutes(i64::from(booking.duration_minutes));
        start < existing_end && existing_start < end
    })
}
