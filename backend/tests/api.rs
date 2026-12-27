use axum::{
    Router,
    body::Body,
    http::{Request, StatusCode},
};
use chrono::{Days, Utc};
use http_body_util::BodyExt;
use pronto_local_api::{app, app_postgres, domain::india_offset};
use serde_json::{Value, json};
use std::str::FromStr;
use tower::ServiceExt;

async fn request(
    app: &Router,
    method: &str,
    uri: &str,
    body: Option<Value>,
) -> (StatusCode, Value) {
    let mut builder = Request::builder().method(method).uri(uri);
    let body = if let Some(value) = body {
        builder = builder.header("content-type", "application/json");
        Body::from(value.to_string())
    } else {
        Body::empty()
    };
    let response = app
        .clone()
        .oneshot(builder.body(body).unwrap())
        .await
        .unwrap();
    let status = response.status();
    let bytes = response.into_body().collect().await.unwrap().to_bytes();
    let json = if bytes.is_empty() {
        Value::Null
    } else {
        serde_json::from_slice(&bytes).unwrap()
    };
    (status, json)
}

fn tomorrow() -> String {
    Utc::now()
        .with_timezone(&india_offset())
        .date_naive()
        .checked_add_days(Days::new(1))
        .unwrap()
        .to_string()
}

fn booking(key: &str, time: &str, items: Value) -> Value {
    json!({
        "client_request_id": key,
        "start_at": format!("{}T{time}:00+05:30", tomorrow()),
        "address": "Example address, Gurugram",
        "items": items
    })
}

#[tokio::test]
async fn catalog_preserves_ios_order_and_prices() {
    let app = app(None).unwrap();
    let (status, catalog) = request(&app, "GET", "/v1/services", None).await;
    assert_eq!(status, StatusCode::OK);
    let ids: Vec<_> = catalog
        .as_array()
        .unwrap()
        .iter()
        .map(|s| s["id"].as_u64().unwrap())
        .collect();
    assert_eq!(
        ids,
        [
            1, 20, 0, 2, 21, 22, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 19
        ]
    );
    assert_eq!(catalog[0]["rating"], "4.9 (239.2k)");
    let (_, shaadi) = request(&app, "GET", "/v1/services/0", None).await;
    assert_eq!(shaadi["durations"][0]["minutes"], 90);
    assert_eq!(shaadi["durations"][0]["price_inr"], 239);
    assert_eq!(shaadi["durations"][1]["price_inr"], 319);
    let (_, bathroom) = request(&app, "GET", "/v1/services/2", None).await;
    assert_eq!(bathroom["durations"][1]["price_inr"], 700);
    assert_eq!(
        request(&app, "GET", "/v1/services/999", None).await.0,
        StatusCode::NOT_FOUND
    );
}

#[tokio::test]
async fn creates_prices_on_server_and_replays_idempotently() {
    let app = app(None).unwrap();
    let body = booking(
        "request-1",
        "12:00",
        json!([
            {"service_id": 0, "minutes": 90, "quantity": 1},
            {"service_id": 2, "minutes": 60, "quantity": 1}
        ]),
    );
    let (status, result) = request(&app, "POST", "/v1/bookings", Some(body.clone())).await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(result["booking"]["total_inr"], 589);
    assert_eq!(result["booking"]["duration_minutes"], 150);
    assert_eq!(result["booking"]["status"], "local_pending");
    let (status, replay) = request(&app, "POST", "/v1/bookings", Some(body.clone())).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(replay["created"], false);
    assert_eq!(replay["booking"]["id"], result["booking"]["id"]);
    let mut changed = body;
    changed["address"] = json!("Another address");
    assert_eq!(
        request(&app, "POST", "/v1/bookings", Some(changed)).await.0,
        StatusCode::CONFLICT
    );
    let (status, saved) = request(&app, "GET", "/v1/bookings/1", None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(saved["total_inr"], 589);
}

#[tokio::test]
async fn rejects_invalid_items_and_client_prices() {
    let app = app(None).unwrap();
    for items in [
        json!([]),
        json!([{"service_id": 999, "minutes": 30, "quantity": 1}]),
        json!([{"service_id": 0, "minutes": 30, "quantity": 1}]),
        json!([{"service_id": 1, "minutes": 30, "quantity": 0}]),
        json!([{"service_id": 1, "minutes": 30, "quantity": 1}, {"service_id": 1, "minutes": 60, "quantity": 1}]),
    ] {
        assert_eq!(
            request(
                &app,
                "POST",
                "/v1/bookings",
                Some(booking("bad", "12:00", items))
            )
            .await
            .0,
            StatusCode::UNPROCESSABLE_ENTITY
        );
    }
    let mut body = booking(
        "bad",
        "12:00",
        json!([{"service_id": 1, "minutes": 30, "quantity": 1}]),
    );
    body["total_inr"] = json!(1);
    assert_eq!(
        request(&app, "POST", "/v1/bookings", Some(body)).await.0,
        StatusCode::BAD_REQUEST
    );
}

#[tokio::test]
async fn availability_excludes_overlaps_and_rejects_invalid_dates() {
    let app = app(None).unwrap();
    let uri = format!("/v1/availability?date={}&duration_minutes=60", tomorrow());
    let (_, before) = request(&app, "GET", &uri, None).await;
    assert_eq!(before["starts"].as_array().unwrap().len(), 9);
    let body = booking(
        "slot",
        "12:00",
        json!([{"service_id": 1, "minutes": 60, "quantity": 1}]),
    );
    assert_eq!(
        request(&app, "POST", "/v1/bookings", Some(body)).await.0,
        StatusCode::CREATED
    );
    let (_, after) = request(&app, "GET", &uri, None).await;
    let starts = after["starts"].as_array().unwrap();
    assert_eq!(starts.len(), 7);
    assert!(
        !starts
            .iter()
            .any(|s| s.as_str().unwrap().contains("T12:30:00"))
    );
    let overlapping = booking(
        "other",
        "12:30",
        json!([{"service_id": 1, "minutes": 30, "quantity": 1}]),
    );
    assert_eq!(
        request(&app, "POST", "/v1/bookings", Some(overlapping))
            .await
            .0,
        StatusCode::CONFLICT
    );
    assert_eq!(
        request(
            &app,
            "GET",
            "/v1/availability?date=2000-01-01&duration_minutes=30",
            None
        )
        .await
        .0,
        StatusCode::UNPROCESSABLE_ENTITY
    );
    assert_eq!(
        request(
            &app,
            "GET",
            "/v1/availability?date=bad&duration_minutes=30",
            None
        )
        .await
        .0,
        StatusCode::BAD_REQUEST
    );
}

#[tokio::test]
async fn file_store_survives_restart_and_rejects_corruption() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("bookings.json");
    let first = app(Some(path.clone())).unwrap();
    let body = booking(
        "persist",
        "14:00",
        json!([{"service_id": 2, "minutes": 60, "quantity": 1}]),
    );
    assert_eq!(
        request(&first, "POST", "/v1/bookings", Some(body)).await.0,
        StatusCode::CREATED
    );
    drop(first);
    let second = app(Some(path.clone())).unwrap();
    let (status, saved) = request(&second, "GET", "/v1/bookings/1", None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(saved["total_inr"], 350);
    std::fs::write(&path, b"invalid json").unwrap();
    assert!(app(Some(path)).is_err());
}

#[tokio::test]
async fn cancellation_is_persistent_idempotent_and_releases_the_slot() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("bookings.json");
    let api = app(Some(path.clone())).unwrap();
    let items = json!([{"service_id": 1, "minutes": 30, "quantity": 1}]);
    let original = booking("cancel-original", "12:00", items.clone());
    assert_eq!(
        request(&api, "POST", "/v1/bookings", Some(original.clone()))
            .await
            .0,
        StatusCode::CREATED
    );
    let (status, cancelled) = request(&api, "POST", "/v1/bookings/1/cancel", None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(cancelled["status"], "cancelled");
    let (status, repeated) = request(&api, "POST", "/v1/bookings/1/cancel", None).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(repeated["status"], "cancelled");
    assert_eq!(
        request(&api, "POST", "/v1/bookings/999/cancel", None)
            .await
            .0,
        StatusCode::NOT_FOUND
    );
    drop(api);
    let reopened = app(Some(path)).unwrap();
    let (_, history) = request(&reopened, "GET", "/v1/bookings", None).await;
    assert_eq!(history.as_array().unwrap().len(), 1);
    assert_eq!(history[0]["status"], "cancelled");
    let (status, replay) = request(&reopened, "POST", "/v1/bookings", Some(original)).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(replay["booking"]["status"], "cancelled");
    assert_eq!(
        request(
            &reopened,
            "POST",
            "/v1/bookings",
            Some(booking("replacement", "12:00", items))
        )
        .await
        .0,
        StatusCode::CREATED
    );
}

const SERIES: &str = "/v1/booking-series";

fn series(key: &str, times: &[&str]) -> Value {
    let day = tomorrow();
    let starts: Vec<_> = times
        .iter()
        .map(|time| format!("{day}T{time}:00+05:30"))
        .collect();
    json!({
        "client_request_id": key,
        "starts_at": starts,
        "address": "Example address, Gurugram",
        "items": [{"service_id": 1, "minutes": 60, "quantity": 1}]
    })
}

#[tokio::test]
async fn series_survives_restart_and_replays_in_request_order_with_current_status() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("bookings.json");
    let api = app(Some(path.clone())).unwrap();
    let body = series("repeat", &["15:00", "12:00", "13:00"]);
    let (status, response) = request(&api, "POST", SERIES, Some(body.clone())).await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(response["created"], true);
    let visits = response["bookings"].as_array().unwrap();
    assert_eq!(visits.len(), 3);
    for (index, visit) in visits.iter().enumerate() {
        assert_eq!(visit["id"], index + 1);
        assert_eq!(visit["request"]["start_at"], body["starts_at"][index]);
        assert_eq!(visit["request"]["client_request_id"], "repeat");
        assert_eq!(visit["total_inr"], 99);
        assert_eq!(visit["status"], "local_pending");
    }
    assert_eq!(
        request(&api, "POST", "/v1/bookings/2/cancel", None).await.0,
        StatusCode::OK
    );
    drop(api);
    let reopened = app(Some(path)).unwrap();
    let (status, replay) = request(&reopened, "POST", SERIES, Some(body.clone())).await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(replay["created"], false);
    assert_eq!(replay["bookings"][0], visits[0]);
    assert_eq!(replay["bookings"][1]["status"], "cancelled");
    assert_eq!(replay["bookings"][2], visits[2]);
    let mut changed = body.clone();
    changed["starts_at"].as_array_mut().unwrap().reverse();
    assert_eq!(
        request(&reopened, "POST", SERIES, Some(changed)).await.0,
        StatusCode::CONFLICT
    );
    let mut different = body.clone();
    different["address"] = json!("Different building");
    assert_eq!(
        request(&reopened, "POST", SERIES, Some(different)).await.0,
        StatusCode::CONFLICT
    );
    assert_eq!(
        request(
            &reopened,
            "POST",
            "/v1/bookings",
            Some(visits[0]["request"].clone())
        )
        .await
        .0,
        StatusCode::CONFLICT
    );
    let other = booking("released", "12:00", body["items"].clone());
    assert_eq!(
        request(&reopened, "POST", "/v1/bookings", Some(other))
            .await
            .0,
        StatusCode::CREATED
    );
    assert_eq!(
        request(&reopened, "GET", "/v1/bookings", None)
            .await
            .1
            .as_array()
            .unwrap()
            .len(),
        4
    );
}

#[tokio::test]
async fn postgres_mode_persists_series_retries_history_and_cancellation() {
    let Ok(url) = std::env::var("PRONTO_TEST_DATABASE_URL") else {
        eprintln!(
            "skipping Postgres integration test; set PRONTO_TEST_DATABASE_URL to a disposable local database"
        );
        return;
    };
    let ssl =
        std::env::var("PRONTO_TEST_DATABASE_SSL_MODE").unwrap_or_else(|_| "verify-full".into());
    let ssl_mode: sqlx::postgres::PgSslMode = ssl.parse().expect("documented SQLx SSL mode");
    let api = app_postgres(&url, ssl_mode)
        .await
        .expect("local Postgres should migrate and start");
    let peer = app_postgres(&url, ssl_mode)
        .await
        .expect("a second backend instance should share the store");
    let options = sqlx::postgres::PgConnectOptions::from_str(&url)
        .expect("valid local database URL")
        .ssl_mode(ssl_mode);
    let fixture_pool = sqlx::postgres::PgPoolOptions::new()
        .connect_with(options)
        .await
        .expect("connect to the disposable fixture database");
    sqlx::query("DELETE FROM pronto_private.bookings WHERE client_request_id LIKE 'pg-test-%'")
        .execute(&fixture_pool)
        .await
        .expect("clear only this test's fictional rows");
    sqlx::query(
        "DELETE FROM pronto_private.booking_submissions WHERE client_request_id LIKE 'pg-test-%'",
    )
    .execute(&fixture_pool)
    .await
    .expect("clear only this test's fictional request keys");
    fixture_pool.close().await;
    let key = format!("pg-test-{}", std::process::id());
    let body = series(&key, &["12:00", "13:30"]);
    let (left, right) = tokio::join!(
        request(&api, "POST", SERIES, Some(body.clone())),
        request(&peer, "POST", SERIES, Some(body.clone()))
    );
    assert!(matches!(left.0, StatusCode::CREATED | StatusCode::OK));
    assert!(matches!(right.0, StatusCode::CREATED | StatusCode::OK));
    assert_ne!(left.0, right.0);
    let created = if left.0 == StatusCode::CREATED {
        left.1
    } else {
        right.1
    };
    assert_eq!(created["bookings"].as_array().unwrap().len(), 2);
    let ids: Vec<_> = created["bookings"]
        .as_array()
        .unwrap()
        .iter()
        .map(|booking| booking["id"].as_u64().unwrap())
        .collect();
    assert_eq!(
        request(&api, "POST", SERIES, Some(body.clone())).await.0,
        StatusCode::OK
    );
    let mut changed = body;
    changed["address"] = json!("Changed request");
    assert_eq!(
        request(&api, "POST", SERIES, Some(changed)).await.0,
        StatusCode::CONFLICT
    );
    let availability_uri = format!("/v1/availability?date={}&duration_minutes=60", tomorrow());
    let (_, occupied) = request(&api, "GET", &availability_uri, None).await;
    assert!(
        occupied["starts"]
            .as_array()
            .unwrap()
            .iter()
            .all(|start| start != &json!(format!("{}T12:00:00+05:30", tomorrow())))
    );
    let (status, cancelled) = request(
        &api,
        "POST",
        &format!("/v1/bookings/{}/cancel", ids[0]),
        None,
    )
    .await;
    assert_eq!(status, StatusCode::OK);
    assert_eq!(cancelled["status"], "cancelled");
    let (_, repeated) = request(
        &api,
        "POST",
        &format!("/v1/bookings/{}/cancel", ids[0]),
        None,
    )
    .await;
    assert_eq!(repeated["status"], "cancelled");
    let restarted = app_postgres(&url, ssl_mode)
        .await
        .expect("a restarted backend should read the same store");
    let (_, replay) = request(
        &restarted,
        "POST",
        SERIES,
        Some(series(&key, &["12:00", "13:30"])),
    )
    .await;
    assert_eq!(replay["bookings"][0]["status"], "cancelled");
    let (_, history) = request(&restarted, "GET", "/v1/bookings", None).await;
    assert!(
        history
            .as_array()
            .unwrap()
            .iter()
            .any(|booking| booking["id"] == ids[0])
    );
    let (_, available) = request(&restarted, "GET", &availability_uri, None).await;
    assert!(
        available["starts"]
            .as_array()
            .unwrap()
            .iter()
            .any(|start| start == &json!(format!("{}T12:00:00+05:30", tomorrow())))
    );
}

#[tokio::test]
async fn series_conflicts_and_bad_visits_leave_no_partial_booking() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("bookings.json");
    let api = app(Some(path.clone())).unwrap();
    let single = booking(
        "taken",
        "15:00",
        json!([{"service_id":1,"minutes":60,"quantity":1}]),
    );
    assert_eq!(
        request(&api, "POST", "/v1/bookings", Some(single)).await.0,
        StatusCode::CREATED
    );
    let initial = std::fs::read(&path).unwrap();
    for body in [
        series("overlap", &["12:00", "12:30"]),
        series("duplicate", &["12:00", "12:00"]),
        series("conflict", &["12:00", "14:30"]),
        series("taken", &["12:00", "13:00"]),
        series("off-grid", &["12:00", "13:45"]),
    ] {
        assert_eq!(
            request(&api, "POST", SERIES, Some(body)).await.0,
            StatusCode::CONFLICT
        );
    }
    let mut outside = series("late", &["12:00", "14:00"]);
    outside["starts_at"][1] = json!("2001-01-01T12:00:00+05:30");
    assert_eq!(
        request(&api, "POST", SERIES, Some(outside)).await.0,
        StatusCode::CONFLICT
    );
    for invalid in [
        series("zero", &[]),
        series("one", &["12:00"]),
        series("eight", &["12:00"; 8]),
        series("", &["12:00", "13:00"]),
    ] {
        assert_eq!(
            request(&api, "POST", SERIES, Some(invalid)).await.0,
            StatusCode::UNPROCESSABLE_ENTITY
        );
    }
    let mut price = series("client-price", &["12:00", "13:00"]);
    price["total_inr"] = json!(1);
    assert_eq!(
        request(&api, "POST", SERIES, Some(price)).await.0,
        StatusCode::BAD_REQUEST
    );
    assert_eq!(std::fs::read(&path).unwrap(), initial);
    assert_eq!(
        request(&api, "GET", "/v1/bookings", None)
            .await
            .1
            .as_array()
            .unwrap()
            .len(),
        1
    );
    let retry = series("conflict", &["12:00", "13:00"]);
    let (status, result) = request(&api, "POST", SERIES, Some(retry)).await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(result["bookings"][0]["id"], 2);
    let conflict = series("other", &["16:00", "13:00"]);
    assert_eq!(
        request(&api, "POST", SERIES, Some(conflict)).await.0,
        StatusCode::CONFLICT
    );
    assert_eq!(
        request(&api, "GET", "/v1/bookings", None)
            .await
            .1
            .as_array()
            .unwrap()
            .len(),
        3
    );
}

#[tokio::test]
async fn series_accepts_seven_visits_and_storage_failure_preserves_state() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("bookings.json");
    let api = app(Some(path.clone())).unwrap();
    let mut body = series("week", &[]);
    let today = Utc::now().with_timezone(&india_offset()).date_naive();
    let visits: Vec<_> = (0..7)
        .map(|offset| {
            let day = today.checked_add_days(Days::new(1 + offset / 2)).unwrap();
            format!("{day}T{}:00:00+05:30", 12 + offset % 2)
        })
        .collect();
    body["starts_at"] = json!(visits);
    std::fs::create_dir(&path).unwrap();
    assert_eq!(
        request(&api, "POST", SERIES, Some(body.clone())).await.0,
        StatusCode::INTERNAL_SERVER_ERROR
    );
    assert_eq!(
        request(&api, "GET", "/v1/bookings", None).await.1,
        json!([])
    );
    std::fs::remove_dir(&path).unwrap();
    let (status, response) = request(&api, "POST", SERIES, Some(body)).await;
    assert_eq!(status, StatusCode::CREATED);
    assert_eq!(response["bookings"].as_array().unwrap().len(), 7);
}
