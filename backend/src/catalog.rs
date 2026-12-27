use serde::Serialize;

#[derive(Debug, Clone, Copy, Serialize)]
pub struct DurationOption {
    pub minutes: u16,
    pub price_inr: u32,
    pub original_price_inr: Option<u32>,
}

#[derive(Debug, Clone, Copy, Serialize)]
pub struct Service {
    pub id: u16,
    pub name: &'static str,
    pub is_new: bool,
    pub rating: Option<&'static str>,
    pub durations: &'static [DurationOption],
}

const fn duration(minutes: u16, price_inr: u32, original_price_inr: Option<u32>) -> DurationOption {
    DurationOption {
        minutes,
        price_inr,
        original_price_inr,
    }
}

const STANDARD: &[DurationOption] = &[
    duration(30, 59, Some(125)),
    duration(60, 99, Some(250)),
    duration(90, 149, Some(375)),
];
const LONG: &[DurationOption] = &[
    duration(30, 59, Some(125)),
    duration(60, 99, Some(250)),
    duration(90, 149, Some(375)),
    duration(120, 198, Some(500)),
    duration(150, 248, Some(625)),
    duration(180, 297, Some(750)),
];
const HOURLY: &[DurationOption] = &[
    duration(30, 59, Some(125)),
    duration(60, 99, Some(250)),
    duration(90, 149, Some(375)),
    duration(120, 199, Some(500)),
    duration(180, 299, Some(750)),
];
const SHAADI: &[DurationOption] = &[duration(90, 239, None), duration(120, 319, None)];
const BATHROOM: &[DurationOption] = &[duration(60, 350, Some(450)), duration(120, 700, Some(900))];
const FRIDGE: &[DurationOption] = &[
    duration(60, 99, Some(250)),
    duration(90, 149, Some(375)),
    duration(120, 198, Some(500)),
    duration(150, 248, Some(625)),
    duration(180, 297, Some(750)),
];
const CABINETS: &[DurationOption] = &[duration(180, 297, Some(750))];
const CAR_PLANTS: &[DurationOption] = &[duration(30, 125, None), duration(60, 250, None)];

const fn service(
    id: u16,
    name: &'static str,
    is_new: bool,
    rating: Option<&'static str>,
    durations: &'static [DurationOption],
) -> Service {
    Service {
        id,
        name,
        is_new,
        rating,
        durations,
    }
}

// Order and identifiers follow the iOS catalog. Prices are local reference data.
pub const SERVICES: &[Service] = &[
    service(1, "Hourly Service", false, Some("4.9 (239.2k)"), HOURLY),
    service(20, "Sevam Verified", false, Some("5.0 (22.3k)"), HOURLY),
    service(0, "Shaadi Shine Bundle", true, None, SHAADI),
    service(2, "Deep Clean Bathroom", true, None, BATHROOM),
    service(21, "Car Surface Cleaning", true, None, CAR_PLANTS),
    service(22, "Plant Care", true, None, CAR_PLANTS),
    service(3, "Bathroom Cleaning", false, Some("4.9 (69.1k)"), STANDARD),
    service(4, "Dusting & Wiping", false, Some("4.9 (37.9k)"), STANDARD),
    service(
        5,
        "Sweeping & Mopping",
        false,
        Some("4.9 (74.6k)"),
        STANDARD,
    ),
    service(6, "Utensils", false, Some("4.9 (60k)"), STANDARD),
    service(7, "Fridge Cleaning", false, Some("4.9 (25.6k)"), FRIDGE),
    service(8, "Kitchen Cleaning", false, Some("4.9 (32.4k)"), STANDARD),
    service(9, "Kitchen Prep", false, Some("4.9 (25.4k)"), STANDARD),
    service(10, "Balcony", false, Some("4.9 (31.2k)"), STANDARD),
    service(11, "Fan cleaning", false, Some("4.9 (29.6k)"), STANDARD),
    service(12, "Ironing & Folding", false, Some("4.8 (27.7k)"), LONG),
    service(13, "Kitchen Cabinets", false, Some("4.9 (22.8k)"), CABINETS),
    service(
        14,
        "Complete Wardrobe",
        false,
        Some("4.9 (22.7k)"),
        CABINETS,
    ),
    service(15, "Window", false, Some("4.9 (26.8k)"), LONG),
    service(16, "Laundry", false, Some("4.9 (24k)"), LONG),
    service(19, "Packing or Unpacking", false, Some("4.9 (23.5k)"), LONG),
];

pub fn find(id: u16) -> Option<&'static Service> {
    SERVICES.iter().find(|service| service.id == id)
}
