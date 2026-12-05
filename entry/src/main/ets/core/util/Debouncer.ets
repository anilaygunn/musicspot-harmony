/**
 * The ArkTS stand-in for the `Task` + `Task.sleep` + `cancel` pattern the iOS
 * build used for every search field. One instance per field.
 */
export class Debouncer {
  private timer: number = -1;
  private generation: number = 0;

  /**
   * Schedules `action`, cancelling whatever was pending. `isCurrent()` is this
   * run's validity check — the replacement for `!Task.isCancelled`, so a reply
   * that arrives after the user typed again is dropped instead of repopulating
   * the list.
   */
  run(delayMs: number, action: (isCurrent: () => boolean) => void): void {
    this.cancel();
    this.generation++;
    const mine: number = this.generation;
    const isCurrent = (): boolean => mine === this.generation;
    this.timer = setTimeout(() => {
      this.timer = -1;
      action(isCurrent);
    }, delayMs);
  }

  /** Also invalidates an action that already started. */
  cancel(): void {
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
    this.generation++;
  }
}

/** `try? await Task.sleep(...)` — used where a retry needs a short pause. */
export function delay(ms: number): Promise<void> {
  return new Promise<void>((resolve: () => void) => {
    setTimeout(resolve, ms);
  });
}
