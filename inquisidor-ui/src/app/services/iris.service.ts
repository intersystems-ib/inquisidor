import { HttpClient, HttpHeaders } from '@angular/common/http';
import { Injectable } from '@angular/core';
import { Observable } from 'rxjs';
import { DetailRequest, TenderDetail } from '../shared/tender-detail/tender-detail';
import { TenderResult } from '../shared/tender-results/tender-result';
import { ReviewContext, ReviewQueue, ReviewQueueFilter, SaveReview } from '../risk-reviews/review';
import { MLStatus } from '../ml-model/ml-model';

const IRIS_API = 'api/inquisidor/';

let httpOptions = {
  headers: new HttpHeaders({ 'Content-Type': 'application/json' })
};

@Injectable({
  providedIn: 'root'
})
export class IrisService {
  mlStatus(incluirDatos = true): Observable<MLStatus> { return this.http.post<MLStatus>(IRIS_API + 'mlStatus', { incluirDatos }, httpOptions); }
  mlTrain(): Observable<unknown> { return this.http.post(IRIS_API + 'mlTrain', {}, httpOptions); }
  mlActivate(id: string, numeroEdicion: number): Observable<unknown> { return this.http.post(IRIS_API + 'mlActivate', { id, numeroEdicion }, httpOptions); }
  mlDeactivate(numeroEdicion: number): Observable<unknown> { return this.http.post(IRIS_API + 'mlDeactivate', { numeroEdicion }, httpOptions); }
  mlRecover(id: string): Observable<unknown> { return this.http.post(IRIS_API + 'mlRecover', { id }, httpOptions); }

  constructor(private http: HttpClient) { }

  getTenders(description: unknown): Observable<TenderResult[]> {
    return this.http.post<TenderResult[]>(
      IRIS_API + 'getTenders', description, httpOptions
    )
  }

  getWinners(filter: String): Observable<any> {
    return this.http.get<Response>(
      IRIS_API + 'getWinners', { ...httpOptions, params: { filter: String(filter) } }
    )
  }

  getContractors(filter: String): Observable<any> {
    return this.http.get<Response>(
      IRIS_API + 'getContractors', { ...httpOptions, params: { filter: String(filter) } }
    )
  }

  getCPV(filter: String): Observable<any> {
    return this.http.get<Response>(
      IRIS_API + 'getCPV', { ...httpOptions, params: { filter: String(filter) } }
    )
  }

  getYears(): Observable<any> {
    return this.http.get<Response>(
      IRIS_API + 'getYears', httpOptions
    )
  }

  getStatistics(filters: any): Observable<any> {
    return this.http.post<Response>(
      IRIS_API + 'getStatistics', filters, httpOptions
    )
  }

  getStatisticsContractors(filters: any): Observable<any> {
    return this.http.post<Response>(
      IRIS_API + 'getStatisticsContractors', filters, httpOptions
    )
  }

  getDashboardStatistics(filters: any): Observable<any> {
    return this.http.post<Response>(
      IRIS_API + 'getDashboardStatistics', filters, httpOptions
    )
  }

  getPublished(description: unknown): Observable<TenderResult[]> {
    return this.http.post<TenderResult[]>(
      IRIS_API + 'getPublished', description, httpOptions
    )
  }

  getExpediente(request: DetailRequest): Observable<TenderDetail> {
    const params = { id: request.id };
    return this.http.get<TenderDetail>(IRIS_API + 'getExpediente', { ...httpOptions, params });
  }

  getRiskReviewQueue(filters: ReviewQueueFilter): Observable<ReviewQueue> {
    return this.http.post<ReviewQueue>(IRIS_API + 'getRiskReviewQueue', filters, httpOptions);
  }

  getRiskReview(id: string): Observable<ReviewContext> {
    return this.http.post<ReviewContext>(IRIS_API + 'getRiskReview', { id }, httpOptions);
  }

  saveRiskReview(review: SaveReview): Observable<ReviewContext> {
    return this.http.post<ReviewContext>(IRIS_API + 'saveRiskReview', review, httpOptions);
  }
}
