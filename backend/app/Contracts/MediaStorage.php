<?php

namespace App\Contracts;

use Illuminate\Http\UploadedFile;

interface MediaStorage
{
    /** @return array{provider:string,public_id:string,url:string,thumbnail_url:?string,width:?int,height:?int,duration:?float} */
    public function upload(UploadedFile $file, string $type): array;

    public function delete(string $publicId, string $type): void;
}
