use crate::types::PortState;

use std::time::Duration;
use tokio::net::TcpStream;
use tokio::time::timeout;

pub fn parse_ports(input: &str) -> Vec<u16> {
    let mut ports = Vec::new();

    for part in input.split(',') {
        let part = part.trim();

        if let Some((start, end)) = part.split_once('-') {
            let start: u16 = match start.parse() {
                Ok(value) => value,
                Err(_) => continue,
            };

            let end: u16 = match end.parse() {
                Ok(value) => value,
                Err(_) => continue,
            };

            if start <= end {
                for port in start..=end {
                    ports.push(port);
                }
            }
        } else if let Ok(port) = part.parse::<u16>() {
            ports.push(port);
        }
    }

    ports.sort_unstable();
    ports.dedup();

    ports
}

fn classify_connect_error(kind: std::io::ErrorKind) -> PortState {
    match kind {
        std::io::ErrorKind::ConnectionRefused => PortState::Closed,
        std::io::ErrorKind::TimedOut => PortState::Filtered,
        _ => PortState::Unreachable,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parse_ports_single() {
        assert_eq!(parse_ports("22"), vec![22]);
    }

    #[test]
    fn parse_ports_multiple() {
        assert_eq!(parse_ports("22,80,443"), vec![22, 80, 443]);
    }

    #[test]
    fn parse_ports_range() {
        assert_eq!(parse_ports("1-3"), vec![1, 2, 3]);
    }

    #[test]
    fn parse_ports_range_single_port() {
        assert_eq!(parse_ports("80-80"), vec![80]);
    }

    #[test]
    fn parse_ports_reversed_range_is_skipped() {
        assert_eq!(parse_ports("100-1"), vec![]);
    }

    #[test]
    fn parse_ports_invalid_entries_are_skipped() {
        assert_eq!(parse_ports("22,abc,80"), vec![22, 80]);
    }

    #[test]
    fn parse_ports_duplicates_are_deduped() {
        assert_eq!(parse_ports("22,22,80,80"), vec![22, 80]);
    }

    #[test]
    fn parse_ports_empty_input() {
        assert_eq!(parse_ports(""), vec![]);
    }

    #[test]
    fn parse_ports_mixed_valid_and_invalid() {
        assert_eq!(parse_ports("1-3,bad,80,100-99,443"), vec![1, 2, 3, 80, 443]);
    }

    #[test]
    fn parse_ports_whitespace_around_commas() {
        assert_eq!(parse_ports(" 22 , 80 , 443 "), vec![22, 80, 443]);
    }

    #[test]
    fn classify_connection_refused() {
        assert!(matches!(
            classify_connect_error(std::io::ErrorKind::ConnectionRefused),
            PortState::Closed
        ));
    }

    #[test]
    fn classify_timed_out() {
        assert!(matches!(
            classify_connect_error(std::io::ErrorKind::TimedOut),
            PortState::Filtered
        ));
    }

    #[test]
    fn classify_permission_denied() {
        assert!(matches!(
            classify_connect_error(std::io::ErrorKind::PermissionDenied),
            PortState::Unreachable
        ));
    }

    #[test]
    fn classify_other() {
        assert!(matches!(
            classify_connect_error(std::io::ErrorKind::BrokenPipe),
            PortState::Unreachable
        ));
    }

    #[test]
    fn classify_connection_reset() {
        assert!(matches!(
            classify_connect_error(std::io::ErrorKind::ConnectionReset),
            PortState::Unreachable
        ));
    }

    #[test]
    fn classify_addr_not_available() {
        assert!(matches!(
            classify_connect_error(std::io::ErrorKind::AddrNotAvailable),
            PortState::Unreachable
        ));
    }
}

pub async fn scan_port(target: &str, port: u16, timeout_duration: Duration) -> PortState {
    let address = format!("{}:{}", target, port);

    match timeout(timeout_duration, TcpStream::connect(&address)).await {
        Ok(Ok(_stream)) => PortState::Open,

        Ok(Err(error)) => classify_connect_error(error.kind()),

        Err(_) => PortState::Filtered,
    }
}
