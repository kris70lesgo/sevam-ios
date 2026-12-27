use sqlx::postgres::PgSslMode;
use std::{env, net::SocketAddr, path::PathBuf, str::FromStr};

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let address: SocketAddr = env::var("PRONTO_BIND")
        .unwrap_or_else(|_| "127.0.0.1:8080".into())
        .parse()?;
    let storage = env::var_os("PRONTO_BOOKINGS_FILE").map(PathBuf::from);
    let app = match env::var("PRONTO_STORAGE")
        .unwrap_or_else(|_| "file".into())
        .as_str()
    {
        "file" => pronto_local_api::app(storage)?,
        "postgres" => {
            let url = env::var("PRONTO_DATABASE_URL")
                .map_err(|_| "PRONTO_DATABASE_URL is required when PRONTO_STORAGE=postgres")?;
            let ssl = env::var("PRONTO_DATABASE_SSL_MODE").unwrap_or_else(|_| "verify-full".into());
            let ssl_mode = PgSslMode::from_str(&ssl)
                .map_err(|_| "PRONTO_DATABASE_SSL_MODE must be disable, require, or verify-full")?;
            pronto_local_api::app_postgres(&url, ssl_mode).await?
        }
        _ => return Err("PRONTO_STORAGE must be file or postgres".into()),
    };
    let listener = tokio::net::TcpListener::bind(address).await?;
    eprintln!("Sevam local API listening on {}", listener.local_addr()?);
    axum::serve(listener, app)
        .with_graceful_shutdown(async {
            let _ = tokio::signal::ctrl_c().await;
        })
        .await?;
    Ok(())
}
