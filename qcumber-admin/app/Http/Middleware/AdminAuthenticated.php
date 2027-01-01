<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;

class AdminAuthenticated
{
    public function handle(Request $request, Closure $next)
    {
        if (
            $request->session()->get('admin_logged_in') !== true ||
            empty($request->session()->get('admin_username'))
        ) {
            return redirect()->route('login');
        }

        return $next($request);
    }
}
