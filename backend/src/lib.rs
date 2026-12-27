pub mod catalog;
pub mod domain;
#[cfg(test)]
mod domain_tests;
mod pg_store;
mod store;

use axum::{
    Json, Router,
    extract::{
        DefaultBodyLimit, Path, Query, State,
        rejection::{JsonRejection, QueryRejection},
    },
    http::StatusCode,
    response::{IntoResponse, Response},
    routing::{get, post},
};
use chrono::{NaiveDate, Utc};
use domain::{Booking, BookingRequest, BookingSeriesRequest, Timestamp};
use pg_store::{PgError, PgStore};
use serde::{Deserialize, Serialize};
use std::{
    path::PathBuf,
    sync::{Arc, Mutex},
};
use store::{CreateError, Store};

#[derive(Clone)]
struct AppState {
    store: Arc<Mutex<Store>>,
    postgres: Option<PgStore>,
}

#[derive(Serialize)]
struct ErrorBody {
    code: &'static str,
    message: String,
}

struct ApiError(StatusCode, ErrorBody);

impl ApiError {
    fn new(status: StatusCode, code: &'static str, message: impl Into<String>) -> Self {
        Self(
            status,
            ErrorBody {
                code,
                message: message.into(),
            },
        )
    }
    fn internal() -> Self {
        Self::new(
            StatusCode::INTERNAL_SERVER_ERROR,
            "internal_error",
            "The local store could not be accessed.",
        )
    }
}

impl IntoResponse for ApiError {
    fn into_response(self) -> Response {
        (self.0, Json(self.1)).into_response()
    }
}

fn now() -> Timestamp {
    Utc::now().with_timezone(&domain::india_offset())
}

pub fn app(storage_path: Option<PathBuf>) -> std::io::Result<Router> {
    let state = AppState {
        store: Arc::new(Mutex::new(Store::open(storage_path)?)),
        postgres: None,
    };
    Ok(router(state))
}

pub async fn app_postgres(
    database_url: &str,
    ssl_mode: sqlx::postgres::PgSslMode,
) -> Result<Router, String> {
    let postgres = PgStore::connect(database_url, ssl_mode)
        .await
        .map_err(|error| format!("database startup failed: {error:?}"))?;
    let state = AppState {
        store: Arc::new(Mutex::new(
            Store::open(None).map_err(|error| error.to_string())?,
        )),
        postgres: Some(postgres),
    };
    Ok(router(state))
}

fn router(state: AppState) -> Router {
    Router::new()
        .route("/health", get(health))
        .route("/v1/services", get(services))
        .route("/v1/services/{id}", get(service))
        .route("/v1/availability", get(availability))
        .route("/v1/bookings", get(booking_history).post(create_booking))
        .route("/v1/booking-series", post(create_series))
        .route("/v1/bookings/{id}", get(booking))
        .route("/v1/bookings/{id}/cancel", post(cancel_booking))
        .layer(DefaultBodyLimit::max(32 * 1024))
        .with_state(state)
}

async fn health() -> Json<serde_json::Value> {
    Json(serde_json::json!({"status": "ok", "mode": "local_demo"}))
}

async fn services() -> Json<&'static [catalog::Service]> {
    Json(catalog::SERVICES)
}

async fn service(Path(id): Path<u16>) -> Result<Json<&'static catalog::Service>, ApiError> {
    catalog::find(id)
        .map(Json)
        .ok_or_else(|| ApiError::new(StatusCode::NOT_FOUND, "not_found", "Service not found."))
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct AvailabilityQuery {
    date: NaiveDate,
    duration_minutes: u16,
}

#[derive(Serialize)]
struct Availability {
    date: NaiveDate,
    duration_minutes: u16,
    timezone: &'static str,
    starts: Vec<Timestamp>,
}

async fn availability(
    State(state): State<AppState>,
    query: Result<Query<AvailabilityQuery>, QueryRejection>,
) -> Result<Json<Availability>, ApiError> {
    let Query(query) = query.map_err(|_| {
        ApiError::new(
            StatusCode::BAD_REQUEST,
            "invalid_query",
            "Provide date (YYYY-MM-DD) and duration_minutes.",
        )
    })?;
    if query.duration_minutes == 0 || query.duration_minutes > 1440 {
        return Err(ApiError::new(
            StatusCode::UNPROCESSABLE_ENTITY,
            "invalid_request",
            "Duration must be between 1 and 1440 minutes.",
        ));
    }
    let now = now();
    domain::validate_date(query.date, now).map_err(|error| {
        ApiError::new(StatusCode::UNPROCESSABLE_ENTITY, error.code, error.message)
    })?;
    let bookings = if let Some(postgres) = state.postgres {
        postgres.bookings().await.map_err(ApiError::from)?
    } else {
        state
            .store
            .lock()
            .map_err(|_| ApiError::internal())?
            .bookings()
            .to_vec()
    };
    let starts = domain::sample_starts(query.date)
        .into_iter()
        .filter(|start| domain::is_available(*start, query.duration_minutes, now, &bookings))
        .collect();
    Ok(Json(Availability {
        date: query.date,
        duration_minutes: query.duration_minutes,
        timezone: "Asia/Kolkata",
        starts,
    }))
}

impl From<CreateError> for ApiError {
    fn from(error: CreateError) -> Self {
        match error {
            CreateError::Validation(error) => {
                ApiError::new(StatusCode::UNPROCESSABLE_ENTITY, error.code, error.message)
            }
            CreateError::Conflict(message) => {
                ApiError::new(StatusCode::CONFLICT, "conflict", message)
            }
            CreateError::Storage(error) => {
                eprintln!("Local store error: {error}");
                ApiError::internal()
            }
        }
    }
}

impl From<PgError> for ApiError {
    fn from(error: PgError) -> Self {
        match error {
            PgError::Validation(error) => {
                ApiError::new(StatusCode::UNPROCESSABLE_ENTITY, error.code, error.message)
            }
            PgError::Conflict(message) => ApiError::new(StatusCode::CONFLICT, "conflict", message),
            PgError::Storage(error) => {
                eprintln!("Postgres store error: {error}");
                ApiError::internal()
            }
            PgError::Data(error) => {
                eprintln!("Postgres data error: {error}");
                ApiError::internal()
            }
        }
    }
}

#[derive(Serialize)]
struct SeriesResponse {
    bookings: Vec<Booking>,
    created: bool,
}

async fn create_series(
    State(state): State<AppState>,
    body: Result<Json<BookingSeriesRequest>, JsonRejection>,
) -> Result<(StatusCode, Json<SeriesResponse>), ApiError> {
    let Json(request) = body.map_err(|_| {
        ApiError::new(
            StatusCode::BAD_REQUEST,
            "invalid_json",
            "Invalid booking series JSON.",
        )
    })?;
    let (bookings, created) = if let Some(postgres) = state.postgres.clone() {
        postgres
            .create_series(request, now())
            .await
            .map_err(ApiError::from)?
    } else {
        tokio::task::spawn_blocking(move || {
            let mut store = state.store.lock().map_err(|_| ApiError::internal())?;
            store.create_series(request, now()).map_err(ApiError::from)
        })
        .await
        .map_err(|_| ApiError::internal())??
    };
    Ok((
        if created {
            StatusCode::CREATED
        } else {
            StatusCode::OK
        },
        Json(SeriesResponse { bookings, created }),
    ))
}

#[derive(Serialize)]
struct CreateResponse {
    booking: Booking,
    created: bool,
}

async fn create_booking(
    State(state): State<AppState>,
    body: Result<Json<BookingRequest>, JsonRejection>,
) -> Result<(StatusCode, Json<CreateResponse>), ApiError> {
    let Json(request) = body.map_err(|_| {
        ApiError::new(
            StatusCode::BAD_REQUEST,
            "invalid_json",
            "Invalid booking JSON.",
        )
    })?;
    let result = if let Some(postgres) = state.postgres.clone() {
        postgres
            .create(request, now())
            .await
            .map_err(ApiError::from)?
    } else {
        tokio::task::spawn_blocking(move || {
            let mut store = state.store.lock().map_err(|_| ApiError::internal())?;
            store.create(request, now()).map_err(ApiError::from)
        })
        .await
        .map_err(|_| ApiError::internal())??
    };
    let (booking, created) = result;
    Ok((
        if created {
            StatusCode::CREATED
        } else {
            StatusCode::OK
        },
        Json(CreateResponse { booking, created }),
    ))
}

async fn booking(
    State(state): State<AppState>,
    Path(id): Path<u64>,
) -> Result<Json<Booking>, ApiError> {
    let bookings = if let Some(postgres) = state.postgres {
        postgres.bookings().await.map_err(ApiError::from)?
    } else {
        state
            .store
            .lock()
            .map_err(|_| ApiError::internal())?
            .bookings()
            .to_vec()
    };
    bookings
        .iter()
        .find(|booking| booking.id == id)
        .cloned()
        .map(Json)
        .ok_or_else(|| ApiError::new(StatusCode::NOT_FOUND, "not_found", "Booking not found."))
}

async fn booking_history(State(state): State<AppState>) -> Result<Json<Vec<Booking>>, ApiError> {
    let bookings = if let Some(postgres) = state.postgres {
        postgres.bookings().await.map_err(ApiError::from)?
    } else {
        state
            .store
            .lock()
            .map_err(|_| ApiError::internal())?
            .bookings()
            .to_vec()
    };
    Ok(Json(bookings.into_iter().rev().collect()))
}

async fn cancel_booking(
    State(state): State<AppState>,
    Path(id): Path<u64>,
) -> Result<Json<Booking>, ApiError> {
    let booking = if let Some(postgres) = state.postgres.clone() {
        postgres.cancel(id).await.map_err(ApiError::from)?
    } else {
        tokio::task::spawn_blocking(move || {
            let mut store = state.store.lock().map_err(|_| ApiError::internal())?;
            store.cancel(id).map_err(|error| {
                eprintln!("Local store error: {error}");
                ApiError::internal()
            })
        })
        .await
        .map_err(|_| ApiError::internal())??
    };
    booking
        .map(Json)
        .ok_or_else(|| ApiError::new(StatusCode::NOT_FOUND, "not_found", "Booking not found."))
}
