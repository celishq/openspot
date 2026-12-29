/** The newest of some asks, so a late answer to an older one never takes the place of a newer one. */
export class Latest {
  private count = 0

  /** Starts an ask; the answer says whether it is still the newest. */
  next(): () => boolean {
    const own = ++this.count
    return () => own === this.count
  }
}
