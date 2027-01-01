<?php

return [
    /*
     * Kredensial login Admin Web.
     * Fallback 'admin' / 'admin123' hanya untuk demo lokal XAMPP.
     * Di server produksi, atur QCUMBER_ADMIN_USER & QCUMBER_ADMIN_PASS di .env.
     */
    'admin_user' => env('QCUMBER_ADMIN_USER', 'admin'),
    'admin_pass' => env('QCUMBER_ADMIN_PASS', 'admin123'),

    'api_path' => env('QCUMBER_API_PATH', '/qcumber-api'),
];
