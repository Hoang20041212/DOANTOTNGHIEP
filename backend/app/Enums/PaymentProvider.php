<?php

namespace App\Enums;

enum PaymentProvider: string
{
    case Cod = 'cod';
    case Momo = 'momo';
    case Vnpay = 'vnpay';
}
