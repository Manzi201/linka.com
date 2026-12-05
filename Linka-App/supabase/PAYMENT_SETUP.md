# Linka Payment Integration Setup Guide

## 1. Run SQL Migration

Go to **Supabase Dashboard → SQL Editor** and run:
```
supabase/migrations/20260001_payments.sql
```

---

## 2. Deploy Edge Functions

```bash
# Install Supabase CLI first: https://supabase.com/docs/guides/cli
supabase login
supabase link --project-ref <your-project-ref>

# Deploy all payment functions
supabase functions deploy mtn-payment
supabase functions deploy airtel-payment
supabase functions deploy payment-status
supabase functions deploy mtn-callback
```

---

## 3. Set Edge Function Secrets

Go to **Supabase Dashboard → Edge Functions → Manage Secrets**, add:

### MTN MoMo (from https://momodeveloper.mtn.com)
| Secret | Value |
|--------|-------|
| `MTN_BASE_URL` | `https://sandbox.momodeveloper.mtn.com` (sandbox) or `https://ericssonbasicapi2.azure-api.net` (production Rwanda) |
| `MTN_COLLECTION_SUBSCRIPTION_KEY` | Your collection product subscription key |
| `MTN_API_USER` | UUID you created via the API (see MTN docs) |
| `MTN_API_KEY` | Key generated for your API User |
| `MTN_ENVIRONMENT` | `sandbox` or `mtnrwanda` |
| `MTN_CALLBACK_URL` | `https://<project-ref>.supabase.co/functions/v1/mtn-callback` |

### Airtel Money (from https://developers.airtel.africa)
| Secret | Value |
|--------|-------|
| `AIRTEL_BASE_URL` | `https://openapiuat.airtel.africa` (sandbox) or `https://openapi.airtel.africa` (production) |
| `AIRTEL_CLIENT_ID` | Your Airtel app client ID |
| `AIRTEL_CLIENT_SECRET` | Your Airtel app client secret |
| `AIRTEL_ENVIRONMENT` | `sandbox` or `production` |

### Auto-set by Supabase (no action needed)
- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY`

---

## 4. MTN MoMo Developer Account Setup

1. Go to https://momodeveloper.mtn.com
2. Create account → Subscribe to **Collection** product
3. Get your `Ocp-Apim-Subscription-Key`
4. Create an API User (sandbox):
   ```bash
   # POST to create API user
   curl -X POST https://sandbox.momodeveloper.mtn.com/v1_0/apiuser \
     -H "X-Reference-Id: <generate-a-uuid>" \
     -H "Ocp-Apim-Subscription-Key: <your-key>" \
     -H "Content-Type: application/json" \
     -d '{"providerCallbackHost": "https://<project>.supabase.co"}'
   ```
5. Create API Key for that user and save both UUID + key

---

## 5. Flow Summary

```
User fills order form
        ↓
Order saved (status=pending, payment_status=unpaid)
        ↓
PaymentSheet opens
        ↓
User enters phone → MTN/Airtel auto-detected
        ↓
App calls Supabase Edge Function (mtn-payment / airtel-payment)
        ↓
Edge Function → MTN/Airtel API → RequestToPay sent
        ↓
User sees "Check your phone!" screen
        ↓
Flutter polls /payment-status every 5 seconds
        ↓
User approves on phone (enters PIN)
        ↓
MTN calls /mtn-callback → DB updated → Order = PAID
        ↓
Flutter poll sees "successful" → Success screen
        ↓
Seller notified via Chat
```

---

## 6. Testing in Sandbox

MTN Sandbox test numbers (always succeed):
- `46733123450` (international format)

To test failure, use any other number.

Airtel Sandbox: use numbers from your Airtel developer portal test accounts.
