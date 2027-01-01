<?php

/**
 * Entry point kompatibilitas subfolder XAMPP (/qcumber-admin) untuk Laravel 9.
 * Memastikan SCRIPT_NAME berada di root subfolder sehingga seluruh route() & asset()
 * bekerja di http://localhost/qcumber-admin sekaligus tetap mendukung php artisan serve (public/).
 */
require __DIR__ . '/public/index.php';
