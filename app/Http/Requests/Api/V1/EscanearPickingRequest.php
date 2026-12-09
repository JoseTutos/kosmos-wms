<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;

/** POST /picking/{orden}/escanear { codigo }: PLT-…, BUL-… o un serial (P5). */
class EscanearPickingRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true; // rol y dueño: Gate en el controlador y OrdenSalida::exigirOperario
    }

    protected function prepareForValidation(): void
    {
        $this->merge(['codigo' => mb_strtoupper(trim((string) $this->input('codigo')))]);
    }

    public function rules(): array
    {
        return [
            'codigo' => ['required', 'string', 'max:60'],
        ];
    }

    public function attributes(): array
    {
        return ['codigo' => 'código escaneado'];
    }
}
