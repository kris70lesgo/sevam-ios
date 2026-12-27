use crate::domain::{
    self, Booking, BookingRequest, BookingSeriesRequest, BookingStatus, DomainError, Timestamp,
};
use serde_json::Value;
use sqlx::{
    PgPool, Row,
    postgres::{PgConnectOptions, PgPoolOptions, PgSslMode},
};
use std::str::FromStr;

static MIGRATOR: sqlx::migrate::Migrator = sqlx::migrate!("./supabase/migrations");

#[derive(Clone)]
pub struct PgStore {
    pool: PgPool,
}

#[derive(Debug)]
pub enum PgError {
    Validation(DomainError),
    Conflict(&'static str),
    Storage(sqlx::Error),
    Data(serde_json::Error),
}

impl PgStore {
    pub async fn connect(database_url: &str, ssl_mode: PgSslMode) -> Result<Self, PgError> {
        let options = PgConnectOptions::from_str(database_url)
            .map_err(PgError::Storage)?
            .ssl_mode(ssl_mode)
            .options([("search_path", "pronto_private,public")]);
        let pool = PgPoolOptions::new()
            .max_connections(8)
            .connect_with(options)
            .await
            .map_err(PgError::Storage)?;
        sqlx::query("CREATE SCHEMA IF NOT EXISTS pronto_private")
            .execute(&pool)
            .await
            .map_err(PgError::Storage)?;
        sqlx::query("REVOKE ALL ON SCHEMA pronto_private FROM PUBLIC")
            .execute(&pool)
            .await
            .map_err(PgError::Storage)?;
        MIGRATOR
            .run(&pool)
            .await
            .map_err(|error| PgError::Storage(sqlx::Error::Migrate(Box::new(error))))?;
        Ok(Self { pool })
    }

    pub async fn bookings(&self) -> Result<Vec<Booking>, PgError> {
        let rows = sqlx::query("SELECT payload FROM pronto_private.bookings ORDER BY id")
            .fetch_all(&self.pool)
            .await
            .map_err(PgError::Storage)?;
        rows.into_iter()
            .map(|row| {
                serde_json::from_value(row.get::<Value, _>("payload")).map_err(PgError::Data)
            })
            .collect()
    }

    pub async fn create(
        &self,
        request: BookingRequest,
        now: Timestamp,
    ) -> Result<(Booking, bool), PgError> {
        let (mut bookings, created) = self.create_visits(vec![request], now).await?;
        Ok((bookings.remove(0), created))
    }

    pub async fn create_series(
        &self,
        request: BookingSeriesRequest,
        now: Timestamp,
    ) -> Result<(Vec<Booking>, bool), PgError> {
        let visits = request.visits().map_err(PgError::Validation)?;
        self.create_visits(visits, now).await
    }

    async fn create_visits(
        &self,
        requests: Vec<BookingRequest>,
        now: Timestamp,
    ) -> Result<(Vec<Booking>, bool), PgError> {
        let first = requests.first().ok_or_else(|| {
            PgError::Validation(DomainError {
                code: "invalid_request",
                message: "Provide at least one visit.".into(),
            })
        })?;
        let request_id = first.client_request_id.clone();
        let quote = domain::validate_request(first).map_err(PgError::Validation)?;
        let fingerprint = serde_json::to_value(&requests).map_err(PgError::Data)?;
        let mut tx = self.pool.begin().await.map_err(PgError::Storage)?;
        lock_bookings(&mut tx).await?;

        let existing = sqlx::query(
            "SELECT request_fingerprint FROM pronto_private.booking_submissions WHERE client_request_id = $1",
        )
        .bind(&request_id)
        .fetch_optional(&mut *tx)
        .await
        .map_err(PgError::Storage)?;
        if let Some(row) = existing {
            let stored: Value = row.get("request_fingerprint");
            let stored_requests: Vec<BookingRequest> =
                serde_json::from_value(stored).map_err(PgError::Data)?;
            if stored_requests != requests {
                return Err(PgError::Conflict(
                    "client_request_id was already used for a different request.",
                ));
            }
            let rows = sqlx::query(
                "SELECT payload FROM pronto_private.bookings WHERE client_request_id = $1 ORDER BY visit_order",
            )
            .bind(&request_id)
            .fetch_all(&mut *tx)
            .await
            .map_err(PgError::Storage)?;
            let bookings = rows
                .into_iter()
                .map(|row| {
                    serde_json::from_value(row.get::<Value, _>("payload")).map_err(PgError::Data)
                })
                .collect::<Result<Vec<_>, _>>()?;
            tx.commit().await.map_err(PgError::Storage)?;
            return Ok((bookings, false));
        }

        let rows = sqlx::query(
            "SELECT payload FROM pronto_private.bookings WHERE status = 'local_pending'",
        )
        .fetch_all(&mut *tx)
        .await
        .map_err(PgError::Storage)?;
        let existing: Vec<Booking> = rows
            .into_iter()
            .map(|row| {
                serde_json::from_value(row.get::<Value, _>("payload")).map_err(PgError::Data)
            })
            .collect::<Result<_, _>>()?;
        let mut new_visits = Vec::with_capacity(requests.len());
        for request in requests {
            if !domain::is_available(request.start_at, quote.duration_minutes, now, &existing)
                || !domain::is_available(request.start_at, quote.duration_minutes, now, &new_visits)
            {
                return Err(PgError::Conflict(
                    "The requested sample slot is unavailable.",
                ));
            }
            new_visits.push(Booking {
                id: 0,
                status: BookingStatus::LocalPending,
                request,
                items: quote.items.clone(),
                total_inr: quote.total_inr,
                duration_minutes: quote.duration_minutes,
            });
        }

        sqlx::query(
            "INSERT INTO pronto_private.booking_submissions (client_request_id, request_fingerprint) VALUES ($1, $2)",
        )
        .bind(&request_id)
        .bind(fingerprint)
        .execute(&mut *tx)
        .await
        .map_err(PgError::Storage)?;

        for (order, booking) in new_visits.iter_mut().enumerate() {
            let start = booking.request.start_at;
            let end = start + chrono::Duration::minutes(i64::from(booking.duration_minutes));
            let id: i64 = sqlx::query_scalar(
                "INSERT INTO pronto_private.bookings (client_request_id, visit_order, start_at, ends_at, status, payload) VALUES ($1, $2, $3, $4, 'local_pending', '{}'::jsonb) RETURNING id",
            )
            .bind(&booking.request.client_request_id)
            .bind(order as i16)
            .bind(start)
            .bind(end)
            .fetch_one(&mut *tx)
            .await
            .map_err(PgError::Storage)?;
            booking.id = id as u64;
            let payload = serde_json::to_value(&*booking).map_err(PgError::Data)?;
            sqlx::query("UPDATE pronto_private.bookings SET payload = $2 WHERE id = $1")
                .bind(id)
                .bind(payload)
                .execute(&mut *tx)
                .await
                .map_err(PgError::Storage)?;
        }
        tx.commit().await.map_err(PgError::Storage)?;
        Ok((new_visits, true))
    }

    pub async fn cancel(&self, id: u64) -> Result<Option<Booking>, PgError> {
        let mut tx = self.pool.begin().await.map_err(PgError::Storage)?;
        lock_bookings(&mut tx).await?;
        let row = sqlx::query("SELECT payload FROM pronto_private.bookings WHERE id = $1")
            .bind(i64::try_from(id).unwrap_or(i64::MAX))
            .fetch_optional(&mut *tx)
            .await
            .map_err(PgError::Storage)?;
        let Some(row) = row else {
            tx.commit().await.map_err(PgError::Storage)?;
            return Ok(None);
        };
        let mut booking: Booking =
            serde_json::from_value(row.get("payload")).map_err(PgError::Data)?;
        if booking.status != BookingStatus::Cancelled {
            booking.status = BookingStatus::Cancelled;
            let payload = serde_json::to_value(&booking).map_err(PgError::Data)?;
            sqlx::query(
                "UPDATE pronto_private.bookings SET status = 'cancelled', payload = $2 WHERE id = $1",
            )
            .bind(booking.id as i64)
            .bind(payload)
            .execute(&mut *tx)
            .await
            .map_err(PgError::Storage)?;
        }
        tx.commit().await.map_err(PgError::Storage)?;
        Ok(Some(booking))
    }
}

async fn lock_bookings(tx: &mut sqlx::Transaction<'_, sqlx::Postgres>) -> Result<(), PgError> {
    sqlx::query("SELECT pg_advisory_xact_lock(81274019, 1)")
        .execute(&mut **tx)
        .await
        .map_err(PgError::Storage)?;
    Ok(())
}
