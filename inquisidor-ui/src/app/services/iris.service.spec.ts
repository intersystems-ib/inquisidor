import { provideHttpClient } from '@angular/common/http';
import { provideHttpClientTesting } from '@angular/common/http/testing';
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
});
