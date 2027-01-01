<?php

namespace Tests\Feature;

use Tests\TestCase;

class QcumberAdminTest extends TestCase
{
    public function test_unauthenticated_root_redirects_to_login(): void
    {
        $response = $this->get('/');
        $response->assertRedirect(route('login'));
    }

    public function test_login_page_renders_successfully(): void
    {
        $response = $this->get('/login');
        $response->assertStatus(200);
        $response->assertSee('Qcumber Web Admin');
    }

    public function test_login_rejects_wrong_credentials(): void
    {
        $response = $this->post('/login', [
            'username' => 'admin',
            'password' => 'salah',
        ]);
        $response->assertRedirect();
        $response->assertSessionHas('login_error');
    }

    public function test_authenticated_admin_can_view_all_pages_and_logout(): void
    {
        $login = $this->post('/login', [
            'username' => (string) config('qcumber.admin_user', 'admin'),
            'password' => (string) config('qcumber.admin_pass', 'admin123'),
        ]);
        $login->assertRedirect(route('dashboard'));

        $this->get('/')->assertStatus(200)->assertSee('Total Pengguna');
        $this->get('/users')->assertStatus(200)->assertSee('Daftar Pengguna Terdaftar');
        $this->get('/users?fcm=1')->assertStatus(200)->assertSee('Perangkat');
        $this->get('/posts')->assertStatus(200)->assertSee('Daftar Postingan Pengguna');
        $this->get('/stories')->assertStatus(200)->assertSee('Daftar Cerita');
        $this->get('/reports')->assertStatus(200)->assertSee('Daftar Laporan Masalah');
        $this->get('/notifications')->assertStatus(200)->assertSee('Notifikasi');
        $this->get('/search?q=qcumber')->assertStatus(200)->assertSee('Hasil Pencarian Global');
        $this->get('/system-status')->assertStatus(200)->assertSee('Status 6 Tabel Database');

        $broadcast = $this->post('/push-broadcast', [
            'title' => 'Pengujian Admin',
            'body' => 'Pesan uji broadcast Web Admin',
            'target_uid' => 'all',
            'redirect_to' => 'dashboard',
        ]);
        $broadcast->assertRedirect(route('dashboard'));
        $broadcast->assertSessionHas('flash_success');

        $logout = $this->post('/logout');
        $logout->assertRedirect(route('login', ['logged_out' => 1]));
        $this->get('/')->assertRedirect(route('login'));
    }
}
