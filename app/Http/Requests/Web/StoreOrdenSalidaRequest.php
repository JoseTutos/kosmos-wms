<?php

namespace App\Http\Requests\Web;

use App\Models\OrdenSalida;
use Carbon\CarbonImmutable;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/**
 * CUS-013: formato del carrito y de los datos de la salida (O7, O8). El carrito llega como JSON en "carrito"
 * y se valida como "items". Las reglas de negocio las revalida OrdenSalidaService (no confía en el carrito).
 */
class StoreOrdenSalidaRequest extends FormRequest
{
    public const MAX_ITEMS = 500;

    public function authorize(): bool
    {
        return $this->user()->can('create', OrdenSalida::class);
    }

    protected function prepareForValidation(): void
    {
        $carrito = json_decode((string) $this->input('carrito', ''), true);

        $items = is_array($carrito) && array_is_list($carrito)
            ? array_map(fn ($item) => is_array($item) ? [
                'tipo'     => strtoupper((string) ($item['tipo'] ?? '')),
                'bulto_id' => $item['bulto_id'] ?? null,
                'linea_id' => $item['linea_id'] ?? null,
                'cantidad' => isset($item['cantidad']) ? $this->decimal($item['cantidad']) : null,
                'seriales' => isset($item['seriales']) && is_array($item['seriales']) ? array_values($item['seriales']) : null,
            ] : $item, $carrito)
            : null;

        $this->merge([
            'items'        => $items,
            'destinatario' => trim((string) $this->input('destinatario')),
        ]);
    }

    public function rules(): array
    {
        $hoy = CarbonImmutable::now(config('kosmos.zona_horaria', 'America/Bogota'))->toDateString();

        return [
            'cliente_id'         => ['required', 'integer', Rule::exists('clientes', 'id')],
            'destinatario'       => ['required', 'string', 'max:255'],
            'fecha_estimada'     => ['required', 'date', 'after_or_equal:'.$hoy],
            'items'              => ['required', 'array', 'min:1', 'max:'.self::MAX_ITEMS],
            'items.*'            => ['array'],
            'items.*.tipo'       => ['required', Rule::in(['COMPLETO', 'PARCIAL', 'SERIAL'])],
            'items.*.bulto_id'   => ['required_if:items.*.tipo,COMPLETO', 'nullable', 'integer'],
            'items.*.linea_id'   => ['required_if:items.*.tipo,PARCIAL,SERIAL', 'nullable', 'integer'],
            'items.*.cantidad'   => ['required_if:items.*.tipo,PARCIAL', 'nullable', 'numeric', 'decimal:0,3', 'gt:0', 'max:99999999999'],
            'items.*.seriales'   => ['required_if:items.*.tipo,SERIAL', 'nullable', 'array', 'min:1', 'max:5000'],
            'items.*.seriales.*' => ['integer', 'distinct'],
        ];
    }

    public function messages(): array
    {
        return [
            'items.required'               => 'Agregue al menos un bulto, una cantidad o un serial al carrito.',
            'items.array'                  => 'El carrito no es válido: recargue la página.',
            'items.max'                    => 'El carrito admite máximo '.self::MAX_ITEMS.' ítems: divida la orden.',
            'fecha_estimada.after_or_equal' => 'La fecha estimada no puede ser anterior a hoy.',
        ];
    }

    public function attributes(): array
    {
        return [
            'cliente_id'         => 'cliente',
            'destinatario'       => 'destinatario',
            'fecha_estimada'     => 'fecha estimada',
            'items.*.tipo'       => 'tipo del ítem :position del carrito',
            'items.*.bulto_id'   => 'bulto del ítem :position del carrito',
            'items.*.linea_id'   => 'línea del ítem :position del carrito',
            'items.*.cantidad'   => 'cantidad del ítem :position del carrito',
            'items.*.seriales'   => 'seriales del ítem :position del carrito',
            'items.*.seriales.*' => 'serial del ítem :position del carrito',
        ];
    }

    /** @return list<array{tipo: string, bulto_id?: int, linea_id?: int, cantidad?: string, seriales?: list<int>}> */
    public function items(): array
    {
        return array_map(fn (array $i) => match ($i['tipo']) {
            'COMPLETO' => ['tipo' => 'COMPLETO', 'bulto_id' => (int) $i['bulto_id']],
            'PARCIAL'  => ['tipo' => 'PARCIAL', 'linea_id' => (int) $i['linea_id'], 'cantidad' => (string) $i['cantidad']],
            'SERIAL'   => ['tipo' => 'SERIAL', 'linea_id' => (int) $i['linea_id'], 'seriales' => array_map('intval', $i['seriales'])],
        }, $this->validated('items'));
    }

    /** @return array{destinatario: string, fecha_estimada: string} */
    public function datos(): array
    {
        return $this->safe()->only(['destinatario', 'fecha_estimada']);
    }

    /** "1.234,5" o "1234,5" → "1234.5" (mismo criterio que StoreBlRequest). */
    private function decimal(mixed $valor): string
    {
        $valor = trim((string) $valor);

        return str_contains($valor, ',') ? str_replace(['.', ','], ['', '.'], $valor) : $valor;
    }
}
