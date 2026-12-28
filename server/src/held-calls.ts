/** The calls that wait for a result of `T`, by the id of what they wait for. */
export class HeldCalls<T> {
  private readonly calls = new Map<string, Set<(result: T) => void>>()

  /** The result of `id`, or `late` once `time` milliseconds pass with none. */
  hold(id: string, time: number, late: T): Promise<T> {
    return new Promise((resolve) => {
      const held = this.calls.get(id) ?? new Set()
      this.calls.set(id, held)
      const end = (result: T) => {
        clearTimeout(timer)
        held.delete(end)
        if (!held.size) this.calls.delete(id)
        resolve(result)
      }
      const timer = setTimeout(() => end(late), time)
      held.add(end)
    })
  }

  /** Gives `result` to each call that waits for `id`, and tells whether one did. */
  end(id: string, result: T): boolean {
    const held = [...(this.calls.get(id) ?? [])]
    for (const end of held) end(result)
    return held.length > 0
  }

  /** Gives `result` to every call. */
  endAll(result: T): void {
    for (const id of [...this.calls.keys()]) this.end(id, result)
  }
}
