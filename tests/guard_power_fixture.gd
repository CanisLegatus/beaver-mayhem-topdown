extends RefCounted
## Explicit fixture energizes manual physical circuits for legacy lit-scene checks.
static func circuit(t,i:int,enabled:bool)->void:
 if t.power_grid.is_on(i)!=enabled:t.power_grid.toggle(i)
 t._sync_breaker_bank(true)
static func all_on(t)->void:
 for i in t.power_grid.CIRCUITS.size():
  if not t.power_grid.is_on(i):t.power_grid.toggle(i)
 t._sync_breaker_bank(true)
