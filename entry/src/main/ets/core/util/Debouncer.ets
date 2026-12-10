export class Debouncer {
  private timer: number = -1;
  private generation: number = 0;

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

  cancel(): void {
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
    this.generation++;
  }
}

export function delay(ms: number): Promise<void> {
  return new Promise<void>((resolve: () => void) => {
    setTimeout(resolve, ms);
  });
}
