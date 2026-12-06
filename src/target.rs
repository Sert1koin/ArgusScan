use std::net::Ipv4Addr;

pub fn parse_targets(input: &str) -> Vec<Ipv4Addr> {
    let mut targets = Vec::new();

    for part in input.split(',') {
        let part = part.trim();

        if let Ok(ip) = part.parse::<Ipv4Addr>() {
            targets.push(ip);
        }
    }

    targets.sort_unstable();
    targets.dedup();

    targets
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parse_targets_single() {
        assert_eq!(
            parse_targets("127.0.0.1"),
            vec![Ipv4Addr::new(127, 0, 0, 1)]
        );
    }

    #[test]
    fn parse_targets_multiple() {
        assert_eq!(
            parse_targets("127.0.0.1,192.168.1.1,10.0.0.1"),
            vec![
                Ipv4Addr::new(10, 0, 0, 1),
                Ipv4Addr::new(127, 0, 0, 1),
                Ipv4Addr::new(192, 168, 1, 1),
            ]
        );
    }

    #[test]
    fn parse_targets_invalid_entries_are_skipped() {
        assert_eq!(
            parse_targets("127.0.0.1,not.an.ip,192.168.1.1"),
            vec![Ipv4Addr::new(127, 0, 0, 1), Ipv4Addr::new(192, 168, 1, 1),]
        );
    }

    #[test]
    fn parse_targets_duplicates_are_deduped() {
        assert_eq!(
            parse_targets("127.0.0.1,127.0.0.1,192.168.1.1"),
            vec![Ipv4Addr::new(127, 0, 0, 1), Ipv4Addr::new(192, 168, 1, 1),]
        );
    }

    #[test]
    fn parse_targets_empty_input() {
        assert_eq!(parse_targets(""), Vec::<Ipv4Addr>::new());
    }

    #[test]
    fn parse_targets_hostnames_are_skipped() {
        assert_eq!(
            parse_targets("localhost,example.com"),
            Vec::<Ipv4Addr>::new()
        );
    }

    #[test]
    fn parse_targets_whitespace_around_commas() {
        assert_eq!(
            parse_targets(" 127.0.0.1 , 192.168.1.1 "),
            vec![Ipv4Addr::new(127, 0, 0, 1), Ipv4Addr::new(192, 168, 1, 1),]
        );
    }
}
