mod cli;
mod scanner;
mod target;
mod types;

use clap::Parser;
use cli::Args;
use scanner::{parse_ports, scan_port};
use target::parse_targets;
use types::PortState;

use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::time::{Duration, Instant};

#[tokio::main]
async fn main() {
    let args = Args::parse();

    let start = Instant::now();

    let ports = parse_ports(&args.ports);

    if ports.is_empty() {
        eprintln!("Error: no valid ports specified.");
        return;
    }

    let targets = parse_targets(&args.target);

    if targets.is_empty() {
        eprintln!("Error: no valid targets specified.");
        return;
    }

    if args.concurrency == 0 {
        eprintln!("Error: concurrency must be greater than 0.");
        return;
    }

    println!("ArgusScan v{}", env!("CARGO_PKG_VERSION"));
    println!("Target: {}", args.target);
    println!("Ports: {}", args.ports);
    println!("Timeout: {} ms", args.timeout);
    println!("Concurrency: {}", args.concurrency);
    println!();

    println!("Targets:");

    for target in &targets {
        println!("  {}", target);
    }

    println!();

    let timeout_duration = Duration::from_millis(args.timeout);

    let total = match targets.len().checked_mul(ports.len()) {
        Some(value) => value,
        None => {
            eprintln!("Error: too many target-port combinations.");
            return;
        }
    };

    if total == 0 {
        eprintln!("Error: no work to scan.");
        return;
    }

    let worker_count = args.concurrency.min(total);

    let counter = Arc::new(AtomicUsize::new(0));
    let targets = Arc::new(targets);
    let ports = Arc::new(ports);

    let mut tasks = Vec::new();

    for _ in 0..worker_count {
        let counter = counter.clone();
        let targets = targets.clone();
        let ports = ports.clone();
        let timeout_duration = timeout_duration;

        let task = tokio::spawn(async move {
            let mut worker_results = Vec::new();

            loop {
                let index =
                    match counter.try_update(Ordering::Relaxed, Ordering::Relaxed, |current| {
                        current.checked_add(1)
                    }) {
                        Ok(previous) => previous,
                        Err(_) => break,
                    };

                if index >= total {
                    break;
                }

                let target_index = index / ports.len();
                let port_index = index % ports.len();

                let target = targets[target_index];
                let port = ports[port_index];

                let state = scan_port(&target.to_string(), port, timeout_duration).await;

                worker_results.push((target, port, state));
            }

            worker_results
        });

        tasks.push(task);
    }

    let mut results = Vec::new();
    let mut scan_incomplete = false;

    for task in tasks {
        match task.await {
            Ok(worker_results) => {
                results.extend(worker_results);
            }
            Err(join_error) => {
                scan_incomplete = true;
                eprintln!(
                    "Warning: a scan worker failed ({}). Results from that worker are lost.",
                    join_error
                );
            }
        }
    }

    if results.len() != total {
        scan_incomplete = true;
        eprintln!(
            "Warning: expected {} scan results but collected {}. Some results may be missing.",
            total,
            results.len()
        );
    }

    results.sort_by_key(|(target, port, _)| (*target, *port));

    let mut open = 0;
    let mut closed = 0;
    let mut filtered = 0;
    let mut unreachable = 0;

    println!("PORT     STATE");

    for (target, port, state) in &results {
        match state {
            PortState::Open => {
                open += 1;

                if targets.len() == 1 {
                    println!("{:>5}/tcp  OPEN", port);
                } else {
                    println!("{}:{}/tcp  OPEN", target, port);
                }
            }

            PortState::Closed => {
                closed += 1;

                if targets.len() == 1 {
                    println!("{:>5}/tcp  CLOSED", port);
                } else {
                    println!("{}:{}/tcp  CLOSED", target, port);
                }
            }

            PortState::Filtered => {
                filtered += 1;
            }

            PortState::Unreachable => {
                unreachable += 1;

                if targets.len() == 1 {
                    println!("{:>5}/tcp  UNREACHABLE", port);
                } else {
                    println!("{}:{}/tcp  UNREACHABLE", target, port);
                }
            }
        }
    }

    let elapsed = start.elapsed();

    println!();
    if scan_incomplete {
        println!("Scan incomplete.");
    } else {
        println!("Scan complete.");
    }
    println!();
    println!("Statistics:");
    println!("  Scanned:   {}", results.len());
    println!("  Open:      {}", open);
    println!("  Closed:    {}", closed);
    println!("  Filtered:  {}", filtered);
    println!("  Unreachable: {}", unreachable);
    println!();
    println!("Time: {:.2?}", elapsed);
}
