import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/rayvvin_theme.dart';
import '../core/uk_constants.dart';
import '../models/merchant_models.dart';
import '../services/rayvvin_api.dart';
import '../state/merchant_session.dart';
import '../widgets/studio_widgets.dart';

class TreasuryScreen extends StatefulWidget {
  const TreasuryScreen({super.key});

  @override
  State<TreasuryScreen> createState() => _TreasuryScreenState();
}

class _TreasuryScreenState extends State<TreasuryScreen> {
  bool _loading = true;
  int _segment = 0; // 0 = Ledger, 1 = Payouts

  List<WalletAccountRecord> _accounts = [];
  List<WalletTransactionRecord> _transactions = [];
  UkBankAccountRecord? _bankAccount;
  List<PayoutRecord> _payouts = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final identity = context.read<MerchantSession>().identity;
    if (identity == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    try {
      final data = await RayvvinApi.instance.fetchTreasury(identity);
      if (!mounted) return;
      setState(() {
        _accounts = data['accounts'] as List<WalletAccountRecord>;
        _transactions = data['transactions'] as List<WalletTransactionRecord>;
        _bankAccount = data['bankAccount'] as UkBankAccountRecord?;
        _payouts = data['payouts'] as List<PayoutRecord>;
      });
    } catch (e) {
      _toast('Could not load GBP treasury: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? RayvvinColors.danger : RayvvinColors.pine,
      ),
    );
  }

  WalletAccountRecord? get _gbpAccount =>
      _accounts.where((a) => a.currency == 'gbp').firstOrNull ??
      _accounts.firstOrNull;

  void _openBankSetupSheet() {
    final identity = context.read<MerchantSession>().identity;
    if (identity == null) return;

    String bankName = _bankAccount?.bankName ?? kUkBanks.first['name']!;
    if (!kUkBanks.any((b) => b['name'] == bankName)) {
      bankName = kUkBanks.first['name']!;
    }

    final sortCtrl = TextEditingController(text: _bankAccount?.sortCode ?? '');
    final acctCtrl =
        TextEditingController(text: _bankAccount?.accountNumber ?? '');
    final holderCtrl = TextEditingController(
      text: _bankAccount?.accountName ?? (identity.shop?.name ?? identity.fullName),
    );
    final ibanCtrl = TextEditingController(text: _bankAccount?.iban ?? '');
    final otpCtrl = TextEditingController();

    bool otpSent = false;
    bool busy = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            6,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _bankAccount == null
                      ? 'Link UK Business Bank'
                      : 'Update UK Business Bank',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Verified via 6-digit email OTP to ${identity.email} for GBP Faster Payments.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: RayvvinColors.lightMutedInk,
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: bankName,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'UK Bank / Electronic Money Institution',
                    prefixIcon: Icon(Icons.account_balance_outlined, size: 18),
                  ),
                  items: kUkBanks
                      .map(
                        (b) => DropdownMenuItem(
                          value: b['name']!,
                          child: Text(b['name']!, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setSheet(() => bankName = v ?? bankName),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: sortCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (val) {
                          final formatted = formatSortCode(val);
                          if (formatted != val) {
                            sortCtrl.value = TextEditingValue(
                              text: formatted,
                              selection: TextSelection.collapsed(
                                offset: formatted.length,
                              ),
                            );
                          }
                        },
                        decoration: const InputDecoration(
                          labelText: 'Sort Code *',
                          hintText: '20-00-00',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: acctCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 8,
                        decoration: const InputDecoration(
                          labelText: '8-Digit Account No *',
                          hintText: '12345678',
                          counterText: '',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: holderCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Account Holder / Business Name *',
                    hintText: 'e.g. Peckham Naija Foods Ltd',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ibanCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'GB IBAN (optional)',
                    hintText: 'GB29 NWBK 6016 1331 9268 19',
                  ),
                ),
                const SizedBox(height: 14),
                if (!otpSent)
                  FilledButton.icon(
                    onPressed: busy
                        ? null
                        : () async {
                            if (!isValidSortCode(sortCtrl.text)) {
                              _toast('Enter a valid 6-digit UK Sort Code (XX-XX-XX).',
                                  error: true);
                              return;
                            }
                            if (!isValidUkAccountNumber(acctCtrl.text)) {
                              _toast('Enter an exact 8-digit UK account number.',
                                  error: true);
                              return;
                            }
                            if (holderCtrl.text.trim().isEmpty) {
                              _toast('Enter the UK account holder name.', error: true);
                              return;
                            }
                            setSheet(() => busy = true);
                            final res = await RayvvinApi.instance.sendVendorOtp(
                              identity: identity,
                              purpose: 'bank_account_update',
                            );
                            if (ctx.mounted) setSheet(() => busy = false);
                            if (res.ok) {
                              if (ctx.mounted) setSheet(() => otpSent = true);
                              _toast(
                                '6-digit verification code sent to ${identity.email}.',
                              );
                            } else {
                              _toast(
                                res.error ?? 'Could not send email OTP.',
                                error: true,
                              );
                            }
                          },
                    icon: busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.mark_email_read_outlined, size: 18),
                    label: Text(
                      busy ? 'Sending Code…' : 'Send 6-Digit Email Code',
                    ),
                  )
                else ...[
                  TextField(
                    controller: otpCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: '6-Digit Email Security Code *',
                      prefixIcon: Icon(Icons.pin_outlined, size: 18),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      TextButton(
                        onPressed: busy
                            ? null
                            : () async {
                                setSheet(() => busy = true);
                                final res = await RayvvinApi.instance
                                    .sendVendorOtp(
                                  identity: identity,
                                  purpose: 'bank_account_update',
                                );
                                if (ctx.mounted) setSheet(() => busy = false);
                                _toast(
                                  res.ok
                                      ? 'Fresh OTP emailed.'
                                      : (res.error ?? 'Resend failed'),
                                  error: !res.ok,
                                );
                              },
                        child: const Text('Resend Code'),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          onPressed: busy
                              ? null
                              : () async {
                                  if (otpCtrl.text.trim().length != 6) {
                                    _toast('Enter the 6-digit OTP code.',
                                        error: true);
                                    return;
                                  }
                                  final bankCode = kUkBanks
                                      .firstWhere(
                                        (b) => b['name'] == bankName,
                                        orElse: () => {'code': 'UKBK'},
                                      )['code']!;
                                  setSheet(() => busy = true);
                                  final res = await RayvvinApi.instance
                                      .saveUkBankAccount(
                                    identity: identity,
                                    bankName: bankName,
                                    bankCode: bankCode,
                                    sortCode: sortCtrl.text,
                                    accountNumber: acctCtrl.text,
                                    accountName: holderCtrl.text,
                                    iban: ibanCtrl.text,
                                    otpCode: otpCtrl.text,
                                  );
                                  if (ctx.mounted) setSheet(() => busy = false);
                                  if (res.ok) {
                                    if (ctx.mounted) Navigator.pop(ctx);
                                    _toast('UK business bank verified and saved.');
                                    await _load();
                                  } else {
                                    _toast(
                                      res.error ?? 'Could not save bank details.',
                                      error: true,
                                    );
                                  }
                                },
                          child: Text(
                            busy ? 'Verifying…' : 'Verify & Save UK Bank',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openWithdrawSheet() {
    final identity = context.read<MerchantSession>().identity;
    if (identity == null) return;
    if (_bankAccount == null) {
      _toast('Link and verify your UK business bank first.', error: true);
      _openBankSetupSheet();
      return;
    }

    final avail = _gbpAccount?.balance ?? 0.0;
    final amountCtrl = TextEditingController(
      text: avail >= 10 ? avail.toStringAsFixed(2) : '',
    );
    final noteCtrl = TextEditingController();
    final otpCtrl = TextEditingController();

    bool otpSent = false;
    bool busy = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            6,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Withdraw GBP (£) via Faster Payments',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: RayvvinColors.mint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _bankAccount!.bankName,
                              style: const TextStyle(
                                color: RayvvinColors.pine,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              'Sort ${_bankAccount!.sortCode} · ${_bankAccount!.maskedAccount}',
                              style: const TextStyle(
                                color: RayvvinColors.sage,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'Available',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: RayvvinColors.sage,
                            ),
                          ),
                          Text(
                            formatPounds(avail, 'gbp'),
                            style: const TextStyle(
                              color: RayvvinColors.pine,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Withdrawal Amount (£ GBP · min £10.00)',
                    prefixText: '£ ',
                    hintText: '50.00',
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final pct in [
                      ('25%', 0.25),
                      ('50%', 0.50),
                      ('Max', 1.0),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          label: Text(pct.$1, style: const TextStyle(fontSize: 12)),
                          onPressed: () {
                            final v = (avail * pct.$2);
                            amountCtrl.text = v.toStringAsFixed(2);
                          },
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Remittance Reference (optional)',
                    hintText: 'e.g. Weekly produce settlement',
                  ),
                ),
                const SizedBox(height: 14),
                if (!otpSent)
                  FilledButton.icon(
                    onPressed: busy
                        ? null
                        : () async {
                            final amt =
                                double.tryParse(amountCtrl.text.trim()) ?? 0;
                            if (amt < 10) {
                              _toast('Minimum UK withdrawal is £10.00.',
                                  error: true);
                              return;
                            }
                            if (amt > avail) {
                              _toast(
                                'Requested amount exceeds available GBP balance.',
                                error: true,
                              );
                              return;
                            }
                            setSheet(() => busy = true);
                            final res = await RayvvinApi.instance.sendVendorOtp(
                              identity: identity,
                              purpose: 'payout_request',
                            );
                            if (ctx.mounted) setSheet(() => busy = false);
                            if (res.ok) {
                              if (ctx.mounted) setSheet(() => otpSent = true);
                              _toast(
                                '6-digit payout security code sent to ${identity.email}.',
                              );
                            } else {
                              _toast(
                                res.error ?? 'Could not send withdrawal OTP.',
                                error: true,
                              );
                            }
                          },
                    icon: busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.lock_clock_outlined, size: 18),
                    label: Text(
                      busy ? 'Sending Code…' : 'Request Payout OTP Code',
                    ),
                  )
                else ...[
                  TextField(
                    controller: otpCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: '6-Digit Payout OTP Code *',
                      prefixIcon: Icon(Icons.pin_outlined, size: 18),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: busy
                        ? null
                        : () async {
                            final amt =
                                double.tryParse(amountCtrl.text.trim()) ?? 0;
                            if (otpCtrl.text.trim().length != 6) {
                              _toast('Enter the 6-digit OTP code.', error: true);
                              return;
                            }
                            setSheet(() => busy = true);
                            final res = await RayvvinApi.instance
                                .requestGbpPayout(
                              identity: identity,
                              amount: amt,
                              otpCode: otpCtrl.text,
                              note: noteCtrl.text,
                            );
                            if (ctx.mounted) setSheet(() => busy = false);
                            if (res.ok) {
                              if (ctx.mounted) Navigator.pop(ctx);
                              _toast(
                                '${formatPounds(amt, 'gbp')} submitted via UK Faster Payments!',
                              );
                              await _load();
                            } else {
                              _toast(
                                res.error ?? 'Payout request failed.',
                                error: true,
                              );
                            }
                          },
                    icon: const Icon(Icons.currency_pound_rounded, size: 18),
                    label: Text(
                      busy ? 'Submitting…' : 'Confirm GBP Withdrawal',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showRemittanceSheet(PayoutRecord p) {
    final snap = p.bankSnapshot;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'UK Remittance Advice',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                StatusBadge(status: p.status),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              formatPounds(p.amount, p.currency),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            _RemitRow('Reference', p.reference.isEmpty ? p.id : p.reference),
            _RemitRow('Date', formatUkDate(p.createdAt, withTime: true)),
            _RemitRow('Rail', 'UK Faster Payments (GBP)'),
            _RemitRow(
              'Destination Bank',
              extractSafeString(snap['bank_name']).isEmpty
                  ? (_bankAccount?.bankName ?? 'UK Bank')
                  : extractSafeString(snap['bank_name']),
            ),
            if (extractSafeString(snap['sort_code']).isNotEmpty)
              _RemitRow('Sort Code', formatSortCode(snap['sort_code'].toString())),
            if (extractSafeString(snap['account_number']).isNotEmpty)
              _RemitRow('Account Number', snap['account_number'].toString()),
            if (p.note.isNotEmpty) _RemitRow('Note', p.note),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? RayvvinColors.darkMutedInk : RayvvinColors.lightMutedInk;
    final gbp = _gbpAccount;
    final balance = gbp?.balance ?? 0.0;
    final pendingCredits = _transactions
        .where((t) =>
            t.type.toLowerCase() == 'credit' &&
            t.status.toLowerCase() == 'pending')
        .fold<double>(0, (s, t) => s + t.amount);
    final totalWithdrawn = _payouts
        .where((p) => p.status.toLowerCase() != 'failed')
        .fold<double>(0, (s, p) => s + p.amount);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          // Deep Botanical Pine Hero GBP Wallet Card
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0E3E36),
                  RayvvinColors.pine,
                  Color(0xFF061E1A),
                ],
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: RayvvinColors.pine.withValues(alpha: 0.24),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'RAYVVIN GBP TREASURY',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.3,
                        color: RayvvinColors.mintBright,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        '£ GBP · UK',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  formatPounds(balance, 'gbp'),
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  gbp?.accountNumber != null
                      ? 'Wallet Ref: ${gbp!.accountNumber}'
                      : 'Available for UK Faster Payments withdrawal',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFB4CFC6),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PENDING CREDITS',
                            style: TextStyle(
                              fontSize: 9.5,
                              letterSpacing: 0.9,
                              color: Color(0xFF9EBDB3),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatPounds(pendingCredits, 'gbp'),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'TOTAL WITHDRAWN',
                            style: TextStyle(
                              fontSize: 9.5,
                              letterSpacing: 0.9,
                              color: Color(0xFF9EBDB3),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatPounds(totalWithdrawn, 'gbp'),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _loading ? null : _openWithdrawSheet,
                        style: FilledButton.styleFrom(
                          backgroundColor: RayvvinColors.teal,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.north_east_rounded, size: 17),
                        label: const Text('Withdraw (£)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _loading ? null : _openBankSetupSheet,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.30),
                          ),
                        ),
                        icon: const Icon(Icons.account_balance_outlined,
                            size: 17),
                        label: Text(
                          _bankAccount == null ? 'Link UK Bank' : 'Edit Bank',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Linked UK Bank Summary Card
          HairlineCard(
            onTap: _openBankSetupSheet,
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isDark ? RayvvinColors.darkSubtle : RayvvinColors.mint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.account_balance_rounded,
                    color: isDark ? RayvvinColors.mintBright : RayvvinColors.pine,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _bankAccount == null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'No UK Bank Account Linked',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Tap to add Sort Code & 8-digit account number.',
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    _bankAccount!.bankName,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const StatusBadge(status: 'verified'),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Sort ${_bankAccount!.sortCode} · ${_bankAccount!.maskedAccount} · ${_bankAccount!.accountName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                          ],
                        ),
                ),
                Icon(Icons.chevron_right_rounded, color: muted),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Sleek Native Pill Switcher: GBP Ledger vs UK Payouts
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark
                  ? RayvvinColors.darkSurface
                  : RayvvinColors.lightSubtle,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _segment = 0),
                    borderRadius: BorderRadius.circular(11),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _segment == 0
                            ? (isDark ? RayvvinColors.teal : RayvvinColors.pine)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        'GBP Ledger (${_transactions.length})',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _segment == 0 ? Colors.white : muted,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _segment = 1),
                    borderRadius: BorderRadius.circular(11),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _segment == 1
                            ? (isDark ? RayvvinColors.teal : RayvvinColors.pine)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        'UK Payouts (${_payouts.length})',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _segment == 1 ? Colors.white : muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_segment == 0) ...[
            if (_transactions.isEmpty)
              const EmptyStateCard(
                icon: Icons.receipt_long_outlined,
                title: 'No GBP wallet entries yet',
                description:
                    'Order settlements and Faster Payments debits appear in your ledger automatically.',
              )
            else
              HairlineCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: _transactions.map((t) {
                    final isCredit = t.type.toLowerCase() == 'credit';
                    return ListTile(
                      leading: CircleAvatar(
                        radius: 18,
                        backgroundColor: (isCredit
                                ? RayvvinColors.teal
                                : RayvvinColors.saffron)
                            .withValues(alpha: 0.14),
                        child: Icon(
                          isCredit
                              ? Icons.south_west_rounded
                              : Icons.north_east_rounded,
                          size: 17,
                          color: isCredit
                              ? RayvvinColors.teal
                              : RayvvinColors.saffron,
                        ),
                      ),
                      title: Text(
                        t.reference,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        formatUkDate(t.createdAt, withTime: true),
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${isCredit ? '+' : '-'}${formatPounds(t.amount, t.currency)}',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: isCredit
                                  ? (isDark
                                      ? RayvvinColors.mintBright
                                      : RayvvinColors.sage)
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 2),
                          StatusBadge(status: t.status),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ] else ...[
            if (_payouts.isEmpty)
              EmptyStateCard(
                icon: Icons.payments_outlined,
                title: 'No UK payouts requested yet',
                description:
                    'Withdraw £10.00 or more anytime to your verified UK bank account via Faster Payments.',
                action: FilledButton(
                  onPressed: _openWithdrawSheet,
                  child: const Text('Request First GBP Payout'),
                ),
              )
            else
              HairlineCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: _payouts.map((p) {
                    final bankLabel = extractSafeString(p.bankSnapshot['bank_name']);
                    return ListTile(
                      onTap: () => _showRemittanceSheet(p),
                      title: Text(
                        formatPounds(p.amount, p.currency),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      subtitle: Text(
                        '${bankLabel.isEmpty ? 'UK Faster Payments' : bankLabel} · ${formatUkDate(p.createdAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusBadge(status: p.status),
                          const SizedBox(width: 4),
                          Icon(Icons.chevron_right_rounded,
                              size: 18, color: muted),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _RemitRow extends StatelessWidget {
  const _RemitRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? RayvvinColors.darkMutedInk
        : RayvvinColors.lightMutedInk;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 124,
            child: Text(label, style: TextStyle(fontSize: 12.5, color: muted)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
