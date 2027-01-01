<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;

class AuthController extends Controller
{
    public function showLogin(Request $request)
    {
        if (
            $request->session()->get('admin_logged_in') === true &&
            !empty($request->session()->get('admin_username'))
        ) {
            return redirect()->route('dashboard');
        }

        return view('auth.login', [
            'loggedOut' => $request->query('logged_out') === '1',
        ]);
    }

    public function login(Request $request)
    {
        $username = trim((string) $request->input('username', ''));
        $password = (string) $request->input('password', '');

        if ($username === '' || $password === '') {
            return back()
                ->withInput(['username' => $username])
                ->with('login_error', 'Username dan password wajib diisi.');
        }

        $expectedUser = (string) config('qcumber.admin_user', 'admin');
        $expectedPass = (string) config('qcumber.admin_pass', 'admin123');

        if (hash_equals($expectedUser, $username) && hash_equals($expectedPass, $password)) {
            $request->session()->regenerate();
            $request->session()->put('admin_logged_in', true);
            $request->session()->put('admin_username', $username);
            $request->session()->put('login_time', date('Y-m-d H:i:s'));

            return redirect()->route('dashboard');
        }

        return back()
            ->withInput(['username' => $username])
            ->with('login_error', 'Username atau password salah.');
    }

    public function logout(Request $request)
    {
        $request->session()->forget(['admin_logged_in', 'admin_username', 'login_time']);
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return redirect()->route('login', ['logged_out' => 1]);
    }
}
