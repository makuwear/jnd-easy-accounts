<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\PaymentGatewayTransaction;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class PaymentGatewayController extends Controller
{
    public function myTransactions(Request $request): JsonResponse
    {
        $rows = PaymentGatewayTransaction::where('user_id', $request->user()->id)
            ->orderByDesc('id')
            ->get();

        return response()->json(['transactions' => $rows]);
    }

    public function createOrder(Request $request): JsonResponse
    {
        $data = $request->validate([
            'company_id' => 'nullable|integer',
            'amount' => 'required|numeric|min:1',
            'currency' => 'nullable|string|max:10',
            'method' => 'nullable|string|max:40',
        ]);

        $tx = PaymentGatewayTransaction::create([
            'user_id' => $request->user()->id,
            'company_id' => $data['company_id'] ?? null,
            'gateway' => 'razorpay',
            'gateway_order_id' => 'order_'.uniqid(),
            'amount' => (float) $data['amount'],
            'currency' => $data['currency'] ?? 'INR',
            'status' => 'created',
            'method' => $data['method'] ?? 'upi',
        ]);

        return response()->json(['transaction' => $tx], 201);
    }

    public function verifyPayment(Request $request): JsonResponse
    {
        $data = $request->validate([
            'gateway_order_id' => 'required|string',
            'gateway_payment_id' => 'required|string',
            'gateway_signature' => 'nullable|string',
            'status' => 'nullable|in:captured,failed,refunded',
        ]);

        $tx = PaymentGatewayTransaction::where('gateway_order_id', $data['gateway_order_id'])->firstOrFail();
        $tx->update([
            'gateway_payment_id' => $data['gateway_payment_id'],
            'gateway_signature' => $data['gateway_signature'] ?? null,
            'status' => $data['status'] ?? 'captured',
            'reconciliation_status' => 'matched',
        ]);

        return response()->json(['transaction' => $tx->fresh()]);
    }

    public function webhook(Request $request): JsonResponse
    {
        $payload = $request->all();
        $orderId = data_get($payload, 'payload.payment.entity.order_id') ?? data_get($payload, 'order_id');
        $paymentId = data_get($payload, 'payload.payment.entity.id') ?? data_get($payload, 'payment_id');
        $status = data_get($payload, 'payload.payment.entity.status') ?? data_get($payload, 'status', 'captured');

        $tx = $orderId ? PaymentGatewayTransaction::where('gateway_order_id', $orderId)->first() : null;
        if ($tx) {
            $tx->update([
                'gateway_payment_id' => $paymentId ?: $tx->gateway_payment_id,
                'status' => $status,
                'webhook_payload' => $payload,
                'reconciliation_status' => 'webhook_synced',
            ]);
        } else {
            PaymentGatewayTransaction::create([
                'gateway' => 'razorpay',
                'gateway_order_id' => $orderId,
                'gateway_payment_id' => $paymentId,
                'amount' => ((float) (data_get($payload, 'payload.payment.entity.amount', 0))) / 100,
                'currency' => data_get($payload, 'payload.payment.entity.currency', 'INR'),
                'status' => $status,
                'webhook_payload' => $payload,
                'reconciliation_status' => 'unmatched_webhook',
            ]);
        }

        return response()->json(['received' => true]);
    }
}
