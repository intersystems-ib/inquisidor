import { afterNextRender, DestroyRef, Directive, ElementRef, inject, input, NgZone, signal } from '@angular/core';

/** Keep charts aligned with their container, including when the side menu moves. */
@Directive({ selector: '[appChartSize]', exportAs: 'chartSize' })
export class ChartSizeDirective {
  readonly legendHeight = input(0);
  readonly view = signal<[number, number] | undefined>(undefined);

  constructor() {
    const element = inject<ElementRef<HTMLElement>>(ElementRef).nativeElement;
    const destroyRef = inject(DestroyRef);
    const zone = inject(NgZone);

    afterNextRender(() => {
      const observer = new ResizeObserver(entries => {
        const { width, height } = entries[0].contentRect;
        const next: [number, number] = [Math.floor(width), Math.floor(height) - this.legendHeight()];
        const previous = this.view();
        if (next[0] > 0 && next[1] > 0 && (next[0] !== previous?.[0] || next[1] !== previous?.[1])) {
          zone.run(() => this.view.set(next));
        }
      });
      observer.observe(element);
      destroyRef.onDestroy(() => observer.disconnect());
    });
  }
}
