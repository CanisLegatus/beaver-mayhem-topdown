#![cfg(feature = "desktop-extension")]
use std::{
    panic::{catch_unwind, AssertUnwindSafe},
    sync::{
        atomic::{AtomicBool, Ordering},
        mpsc::{sync_channel, Receiver},
        Arc,
    },
    thread,
    time::{Duration, Instant},
};

use foolfish_cli::{ffen::parse_ffen, notation::format_move};
use foolfish_search::ismcts_run;
use godot::{classes::IRefCounted, prelude::*};

struct Request {
    cancel: Arc<AtomicBool>,
    response: Receiver<String>,
    deadline: Instant,
}

#[derive(GodotClass)]
#[class(base=RefCounted)]
struct BeaverFoolfish {
    base: Base<RefCounted>,
    request: Option<Request>,
    busy: Arc<AtomicBool>,
    seed: u64,
}

#[godot_api]
impl IRefCounted for BeaverFoolfish {
    fn init(base: Base<RefCounted>) -> Self {
        Self {
            base,
            request: None,
            busy: Arc::new(AtomicBool::new(false)),
            seed: 1,
        }
    }
}

impl Drop for BeaverFoolfish {
    fn drop(&mut self) {
        self.abort();
    }
}

impl BeaverFoolfish {
    fn abort(&mut self) {
        if let Some(request) = self.request.take() {
            request.cancel.store(true, Ordering::Relaxed);
        }
    }
}

#[godot_api]
impl BeaverFoolfish {
    #[func]
    fn begin(&mut self, ffen: GString, budget_ms: i64) -> bool {
        self.abort();
        if self.busy.swap(true, Ordering::AcqRel) {
            return false;
        }
        let info = ffen.to_string();
        let seed = self.seed;
        self.seed = self.seed.wrapping_add(1);
        let budget = Duration::from_millis(budget_ms.clamp(1, 50) as u64);
        let deadline = Instant::now() + budget;
        let cancel = Arc::new(AtomicBool::new(false));
        let worker_cancel = Arc::clone(&cancel);
        let worker_busy = Arc::clone(&self.busy);
        let (sender, response) = sync_channel(1);
        let started = thread::Builder::new().name("beaver-foolfish".into()).spawn(move || {
            // Call the single-worker timed search directly. The CLI's exact root solver
            // bypasses its movetime setting. This path does not call it.
            let result = catch_unwind(AssertUnwindSafe(|| {
                let info = parse_ffen(&info).ok()?;
                if !info.my_turn || worker_cancel.load(Ordering::Relaxed) {
                    return None;
                }
                let scored = ismcts_run(&info, 8192, seed, Some(deadline), &worker_cancel, None);
                if Instant::now() > deadline + Duration::from_millis(32)
                    || worker_cancel.load(Ordering::Relaxed)
                {
                    return None;
                }
                Some(format_move(scored.best, &info.table))
            }));
            if let Ok(Some(best)) = result {
                let _ = sender.try_send(best);
            }
            worker_busy.store(false, Ordering::Release);
        });
        if started.is_err() {
            self.busy.store(false, Ordering::Release);
            return false;
        }
        self.request = Some(Request { cancel, response, deadline });
        true
    }

    #[func]
    fn poll_move(&mut self) -> GString {
        let Some(request) = &self.request else {
            return GString::new();
        };
        if let Ok(best) = request.response.try_recv() {
            self.request.take();
            return GString::from(best.as_str());
        }
        if Instant::now() > request.deadline + Duration::from_millis(32) {
            self.abort();
        }
        GString::new()
    }

    #[func]
    fn cancel(&mut self) {
        self.abort();
    }
}

struct BeaverFoolfishExtension;

#[gdextension]
unsafe impl ExtensionLibrary for BeaverFoolfishExtension {}
