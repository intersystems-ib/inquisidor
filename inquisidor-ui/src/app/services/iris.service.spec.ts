import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';

import { IrisService } from './iris.service';

describe('IrisService', () => {
  let service: IrisService;

  beforeEach(() => {
    TestBed.configureTestingModule({
      providers: [provideHttpClient(), provideHttpClientTesting()]
    });
    service = TestBed.inject(IrisService);
  });

  it('should be created', () => {
    expect(service).toBeTruthy();
  });

  afterEach(() => TestBed.inject(HttpTestingController).verify());

  it('passes the complete source identifier as one query parameter', () => {
    const id = 'https://example.com/feed?id=23&version=2+3';
    service.getExpediente({ id }).subscribe();
    const request = TestBed.inject(HttpTestingController).expectOne(req => req.url.endsWith('/getExpediente'));
    expect(request.request.params.get('id')).toBe(id);
    expect(request.request.urlWithParams).toContain('%26version');
    request.flush({});
  });

  it('posts the explicit review decision and source version without adding an author', () => {
    const body = { id: 'urn:test:entry', huellaOrigen: 'a'.repeat(64), versionCaracteristicas: '1.0',
      numeroEdicion: 0, requiereRevision: false, comentarios: 'Comprobado con el anuncio original' };
    service.saveRiskReview(body).subscribe();
    const request = TestBed.inject(HttpTestingController).expectOne('api/inquisidor/saveRiskReview');
    expect(request.request.method).toBe('POST');
    expect(request.request.body).toEqual(body);
    expect(request.request.body.requiereRevision).toBeFalse();
    expect(request.request.body.autor).toBeUndefined();
    request.flush({});
  });


});
