<?php

namespace App\Services;

use App\Models\Company;
use App\Models\CompanyUser;
use App\Models\Configuration;
use App\Models\Ledger;
use App\Models\Unit;

class CompanyBootstrapService
{
    public function initializeCompany(Company $company): void
    {
        CompanyUser::firstOrCreate(
            ['company_id' => $company->id, 'user_id' => $company->user_id],
            [
                'email' => $company->owner->email,
                'user_name' => $company->owner->name,
                'access_type' => 'Admin',
                'is_active' => true,
            ]
        );

        // Exact legacy system ledgers from DatabaseHelper.java
        $defaultGroup = Ledger::create([
            'company_id' => $company->id,
            'name' => 'Default',
            'under_id' => 0,
            'is_group' => true,
            'is_ledger' => false,
            'is_system' => true,
            'account_type' => '',
        ]);

        $systemLedgers = [
            ['Sales', 'Credit'],
            ['Purchase', 'Debit'],
            ['Cash', 'Credit'],
            ['Bank', 'Debit'],
            ['Purchase Return', 'Credit'],
            ['Sale Return', 'Debit'],
        ];

        foreach ($systemLedgers as [$name, $type]) {
            Ledger::create([
                'company_id' => $company->id,
                'name' => $name,
                'under_id' => $defaultGroup->id,
                'is_group' => false,
                'is_ledger' => true,
                'is_system' => true,
                'account_type' => $type,
            ]);
        }

        // Default units matching legacy Precision 3
        Unit::create([
            'company_id' => $company->id,
            'name' => 'Gram',
            'short_name' => 'gm',
            'unit_precision' => 3,
        ]);
        Unit::create([
            'company_id' => $company->id,
            'name' => 'Piece',
            'short_name' => 'pcs',
            'unit_precision' => 0,
        ]);

        // Exact legacy Configuration defaults
        $configs = [
            ['DateFormat', 'DateFormat', $company->date_format ?: 'yyyy-MM-dd'],
            ['Short_Credit', 'Strings', '-'],
            ['Short_Debit', 'Strings', '+'],
            ['Short_DrCr_Position', 'Strings', 'Prefix'],
            ['Mode', 'Mode', $company->mode ?: 'Simple'],
            ['ShowAccountGroup', 'Feature', 'No'],
            ['ShowItemizedSales', 'Feature', 'Yes'],
            ['ShowItemizedPurchase', 'Feature', 'Yes'],
            ['ShowItemizedPayment', 'Feature', 'Yes'],
            ['ShowItemizedReceipt', 'Feature', 'Yes'],
            ['AutoPostPoneToDo', 'Feature', 'Yes'],
            ['AllowMultiCurrency', 'Feature', $company->currency_count > 1 ? 'Yes' : 'No'],
            ['ShowBhavInVoucher', 'Feature', 'No'],
            ['ExtraChargeRate', 'Strings', 'ExtraCharge Rate'],
            ['ShowExtraChargeRate', 'Feature', 'No'],
            ['AllowFutureVoucher', 'Feature', 'No'],
            ['CurrencyCount', 'Integer', (string) ($company->currency_count ?: 1)],
            ['Maintain Stock', 'Maintain Stock', 'Nett Quantity'],
            ['MultiplierInPrint', 'MultiplierInPrint', '1'],
            ['EnableGST', 'Feature', 'No'],
            ['Tax_Name', 'Strings', 'Tax'],
            ['Tax_Value', 'Strings', '3.0'],
            ['PartyWicePriceList', 'Feature', 'No'],
            ['EnableExcelImport', 'Feature', 'Yes'],
            ['FreezeDate', 'Freeze', ''],
        ];

        foreach ($configs as [$name, $category, $value]) {
            Configuration::updateOrCreate(
                ['company_id' => $company->id, 'name' => $name],
                ['category' => $category, 'value' => $value]
            );
        }
    }
}
