/// Carries a value that is not `Sendable` across a concurrency boundary
/// where the code guarantees it is not used from two threads at once,
/// for example a PhotoKit result handed from its callback queue to the main actor.
nonisolated struct UncheckedSendable<Value>: @unchecked Sendable {
    let value: Value
}
