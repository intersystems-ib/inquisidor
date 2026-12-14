import { Component, DestroyRef, inject, signal } from '@angular/core';
import { DatePipe, DecimalPipe, PercentPipe } from '@angular/common';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { Observable, Subscription, timer } from 'rxjs';
import { IrisService } from '../services/iris.service';
import { MLData, MLRun, MLStatus } from './ml-model';

@Component({
  selector: 'app-ml-model', imports: [DatePipe, DecimalPipe, PercentPipe],
  templateUrl: './ml-model.component.html', styleUrl: './ml-model.component.scss'
})
export class MLModelComponent {
  private readonly service = inject(IrisService);
  private readonly destroyRef = inject(DestroyRef);
  private poll?: Subscription;
  readonly state = signal<MLStatus | null>(null);
  readonly data = signal<MLData | null>(null);
  readonly loading = signal(false);
  readonly working = signal(false);
  readonly error = signal('');
  readonly message = signal('');
  constructor() { this.refresh(); }
  busy(): boolean { return !!this.state()?.ejecuciones.some(r => ['en_cola', 'entrenando', 'validando'].includes(r.estado)); }
  canTrain(): boolean {
    const s = this.state();
    return !!s?.puedeGestionar && s.motor.disponible && !s.deshabilitado && !!this.data()?.apto && !this.busy() && !this.working() && !this.loading();
  }
  canActivate(run: MLRun): boolean {
    return !!this.state()?.puedeGestionar && run.aptoActivacion && this.state()?.configuracion.idActiva !== run.id && !this.working() && !this.loading();
  }
  refresh(includeData = true): void {
    if (this.loading()) return;
    this.poll?.unsubscribe();
    this.loading.set(true); this.error.set('');
    this.service.mlStatus(includeData).pipe(takeUntilDestroyed(this.destroyRef)).subscribe({
      next: value => {
        this.state.set(value);
        if (value.datos) this.data.set(value.datos);
        this.loading.set(false);
        if (this.busy()) this.poll = timer(3000).pipe(takeUntilDestroyed(this.destroyRef)).subscribe(() => this.refresh(false));
      },
      error: error => { this.loading.set(false); this.error.set(error.error?.error || 'No se ha podido consultar el modelo. Pulsa Actualizar para reintentar.'); }
    });
  }
  train(): void { if (this.canTrain()) this.action(this.service.mlTrain(), 'Entrenamiento solicitado. La validación se ejecutará después.'); }
  activate(run: MLRun): void {
    if (this.canActivate(run)) this.action(this.service.mlActivate(run.id, this.state()!.configuracion.numeroEdicion), 'Versión activada para las nuevas consultas.');
  }
  deactivate(): void {
    const s = this.state();
    if (s?.puedeGestionar && s.configuracion.idActiva && !this.working()) this.action(this.service.mlDeactivate(s.configuracion.numeroEdicion), 'Modelo desactivado.');
  }
  recover(run: MLRun): void {
    if (this.state()?.puedeGestionar && run.puedeRecuperar && !this.working()) this.action(this.service.mlRecover(run.id), 'Ejecución marcada como interrumpida. Puedes volver a entrenar.');
  }
  private action(request: Observable<unknown>, message: string): void {
    this.working.set(true); this.error.set(''); this.message.set('');
    request.pipe(takeUntilDestroyed(this.destroyRef)).subscribe({
      next: () => { this.working.set(false); this.message.set(message); this.refresh(); },
      error: error => { this.working.set(false); this.refresh(); this.error.set(error.error?.error || 'No se ha podido realizar la operación.'); }
    });
  }
}
