<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Company;
use App\Models\Order;
use App\Models\OrderItem;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class OrderController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $query = Order::with(['party', 'items'])
            ->where('company_id', $company->id)
            ->where('is_deleted', false);

        if ($type = $request->query('order_type')) {
            $query->where('order_type', $type);
        }

        return response()->json(['orders' => $query->orderByDesc('order_date')->get()]);
    }

    public function store(Request $request): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $data = $request->validate([
            'order_type' => 'required|in:order,vendor',
            'order_date' => 'required|date',
            'due_date' => 'nullable|date',
            'party_ledger_id' => 'nullable|integer',
            'note' => 'nullable|string',
            'status' => 'nullable|string|max:30',
            'items' => 'required|array|min:1',
        ]);

        $order = DB::transaction(function () use ($company, $data) {
            $order = Order::create([
                'company_id' => $company->id,
                'order_type' => $data['order_type'],
                'order_date' => $data['order_date'],
                'due_date' => $data['due_date'] ?? null,
                'party_ledger_id' => $data['party_ledger_id'] ?? null,
                'note' => $data['note'] ?? null,
                'status' => $data['status'] ?? 'Pending',
            ]);

            foreach ($data['items'] as $row) {
                OrderItem::create([
                    'company_id' => $company->id,
                    'order_id' => $order->id,
                    'item_id' => $row['item_id'] ?? null,
                    'barcoded_item_id' => $row['barcoded_item_id'] ?? null,
                    'item_name' => $row['item_name'] ?? 'Item',
                    'quantity' => (float) ($row['quantity'] ?? 1),
                    'unit' => $row['unit'] ?? null,
                    'unit_display_name' => $row['unit_display_name'] ?? 'pcs',
                ]);
            }

            return $order->load(['party', 'items']);
        });

        return response()->json(['order' => $order], 201);
    }

    public function update(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        $order = Order::where('company_id', $company->id)->where('id', $id)->where('is_deleted', false)->firstOrFail();
        $order->update($request->only(['status', 'due_date', 'note']));

        return response()->json(['order' => $order->load(['party', 'items'])]);
    }

    public function destroy(Request $request, int $id): JsonResponse
    {
        /** @var Company $company */
        $company = $request->attributes->get('company');
        Order::where('company_id', $company->id)->where('id', $id)->update(['is_deleted' => true]);

        return response()->json(['message' => 'Order deleted.']);
    }
}
