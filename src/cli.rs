use clap::Parser;

#[derive(Parser, Debug)]
#[command(
    name = "argusscan",
    version,
    about = "A simple TCP network scanner written in Rust"
)]
pub struct Args {
    /// Target IPv4 address
    pub target: String,

    /// Ports to scan: 22,80,443 or 1-1000
    #[arg(short, long, default_value = "22,80,443")]
    pub ports: String,

    /// Connection timeout in milliseconds
    #[arg(short, long, default_value_t = 500)]
    pub timeout: u64,

    /// Maximum number of simultaneous scans
    #[arg(short, long, default_value_t = 100)]
    pub concurrency: usize,
}
