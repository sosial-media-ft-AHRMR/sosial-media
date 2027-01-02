<?php

namespace App\Http\Controllers;

use Illuminate\Support\Facades\DB;
use Throwable;

class MediaController extends Controller
{
    public function show(string $type, string $id)
    {
        $raw = null;

        try {
            if ($type === 'user') {
                $raw = DB::table('users')->where('uid', $id)->value('photo_url');
            } elseif ($type === 'post') {
                $raw = DB::table('posts')->where('id', (int) $id)->value('image_url');
            } elseif ($type === 'story') {
                $raw = DB::table('stories')->where('id', (int) $id)->value('image_url');
            } else {
                abort(404);
            }
        } catch (Throwable) {
            abort(404);
        }

        $raw = trim((string) ($raw ?? ''));
        if ($raw === '') {
            abort(404);
        }

        if (preg_match('#^data:(image/[a-zA-Z0-9.+-]+);base64,(.+)$#is', $raw, $m)) {
            $binary = base64_decode(preg_replace('/\s+/', '', $m[2]) ?? '', true);
            if ($binary === false || $binary === '') {
                abort(404);
            }

            return response($binary, 200, [
                'Content-Type' => strtolower($m[1]),
                'Cache-Control' => 'private, max-age=3600',
            ]);
        }

        if (preg_match('#^https?://#i', $raw)) {
            return redirect()->away($raw);
        }

        abort(404);
    }
}
