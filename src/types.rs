#[derive(Debug, Clone, Copy)]
pub enum PortState {
    Open,
    Closed,
    Filtered,
    Unreachable,
}
