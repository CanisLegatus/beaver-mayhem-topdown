// One move per process. No Godot linkage or access to the game state.
use foolfish_cli::{ffen::parse_ffen, notation::format_move};
use foolfish_search::ismcts_run;
use std::{env, sync::atomic::AtomicBool, time::{Duration, Instant}};

fn main() {
    let mut args = env::args().skip(1);
    let Some(ffen) = args.next() else { std::process::exit(2) };
    let ms = args.next().and_then(|v| v.parse::<u64>().ok());
    let seed = args.next().and_then(|v| v.parse::<u64>().ok());
    let (Some(ms @ 1..=50), Some(seed)) = (ms, seed) else { std::process::exit(2) };
    if args.next().is_some() || ffen.len() > 1024 || !ffen.is_ascii() { std::process::exit(2); }
    let Ok(info) = parse_ffen(&ffen) else { std::process::exit(2) };
    if !info.my_turn { std::process::exit(2); }
    let deadline = Instant::now() + Duration::from_millis(ms);
    // CLI root exact solver ignores movetime. Use bounded information-set search directly.
    let result = ismcts_run(&info, 8192, seed, Some(deadline), &AtomicBool::new(false), None);
    if Instant::now() > deadline + Duration::from_millis(32) { std::process::exit(3); }
    println!("{}", format_move(result.best, &info.table));
}
