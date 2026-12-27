use crate::domain::*;
use chrono::NaiveDate;

fn timestamp(value: &str) -> Timestamp {
    Timestamp::parse_from_rfc3339(value).unwrap()
}

#[test]
fn india_calendar_controls_date_and_slot_validation() {
    let now = timestamp("2026-12-24T20:00:00+00:00");
    let today = NaiveDate::from_ymd_opt(2026, 12, 25).unwrap();
    assert!(validate_date(today, now).is_ok());
    assert!(validate_date(NaiveDate::from_ymd_opt(2026, 12, 24).unwrap(), now).is_err());
    assert!(validate_date(NaiveDate::from_ymd_opt(2026, 12, 31).unwrap(), now).is_ok());
    assert!(validate_date(NaiveDate::from_ymd_opt(2027, 1, 1).unwrap(), now).is_err());
    assert!(is_available(
        timestamp("2026-12-25T06:30:00Z"),
        30,
        now,
        &[]
    ));
    assert!(!is_available(
        timestamp("2026-12-25T06:45:00Z"),
        30,
        now,
        &[]
    ));
}

#[test]
fn does_not_offer_past_slots() {
    let now = timestamp("2026-12-25T14:00:00+05:30");
    assert!(!is_available(
        timestamp("2026-12-25T13:30:00+05:30"),
        30,
        now,
        &[]
    ));
    assert!(!is_available(now, 30, now, &[]));
    assert!(is_available(
        timestamp("2026-12-25T14:30:00+05:30"),
        30,
        now,
        &[]
    ));
}
