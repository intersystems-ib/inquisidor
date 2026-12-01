import { Component } from '@angular/core';
import { HttpErrorResponse } from '@angular/common/http';
import { finalize } from 'rxjs';

import { ReactiveFormsModule, FormBuilder, FormGroup, Validators } from '@angular/forms';
import { Router } from '@angular/router';

// Angular Material
import { MatFormFieldModule } from '@angular/material/form-field';
import { MatInputModule } from '@angular/material/input';
import { MatButtonModule } from '@angular/material/button';
import { MatCardModule } from '@angular/material/card';
import { MatIconModule } from '@angular/material/icon';
import { AuthService } from '../services/auth.service';
import { StorageService } from '../services/storage.service';

@Component({
  selector: 'app-login',
  standalone: true,
  imports: [ReactiveFormsModule, MatFormFieldModule, MatInputModule, MatButtonModule, MatCardModule, MatIconModule],
  templateUrl: './login.component.html',
  styleUrl: './login.component.scss'
})
export class LoginComponent {
  loginForm: FormGroup;
  submitted = false;
  isLoggedIn = false;
  hide = true;
  submitting = false;
  errorMessage = '';

  constructor(private fb: FormBuilder,
    private authService: AuthService,
    private storageService: StorageService,
    private router: Router
  ) {
    this.loginForm = this.fb.group({
      username: ['', Validators.required],
      password: ['', Validators.required]
    });
  }

  ngOnInit(): void {
    if (this.storageService.isLoggedIn()) {
      this.isLoggedIn = true;
      this.router.navigate(['home']);
    }
  }

  onSubmit() {
    this.submitted = true;
    this.errorMessage = '';
    if (this.loginForm.valid && !this.submitting) {
      this.submitting = true;
      const { username, password } = this.loginForm.value;
      this.authService.login(username, password).pipe(
        finalize(() => this.submitting = false)
      ).subscribe({
        next: data => {
          this.storageService.save(data.access_token, data.exp)
          this.router.navigate(['home']);
        },
        error: (error: HttpErrorResponse) => {
          this.errorMessage = error.status === 401 || error.status === 403
            ? 'El usuario o la contraseña no son correctos.'
            : 'No se puede iniciar sesión en este momento. Inténtalo de nuevo más tarde.';
        }
      });
    }
  }
}
