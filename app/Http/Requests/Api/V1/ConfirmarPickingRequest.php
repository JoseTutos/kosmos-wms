<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;

/** POST /picking/{orden}/confirmar { detalle_id, cantidad }: cantidad de una línea PARCIAL (P5, P6). */
class ConfirmarPickingRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $cantidad = trim((string) $this->input('cantidad'));

        if (str_contains($cantidad, ',')) {
            $cantidad = str_replace(['.', ','], ['', '.'], $cantidad);
        }

        $this->merge(['cantidad' => $cantidad]);
    }

    public function rules(): array
    {
        return [
            'detalle_id' => ['required', 'integer'],
            'cantidad'   => ['required', 'numeric', 'decimal:0,3', 'gt:0', 'max:99999999999'],
        ];
    }

    public function attributes(): array
    {
        return ['detalle_id' => 'línea', 'cantidad' => 'cantidad'];
    }
}
