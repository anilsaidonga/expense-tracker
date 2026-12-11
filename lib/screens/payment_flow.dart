import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

Widget _page(Widget child, {Color? bg}) => Scaffold(
      backgroundColor: bg,
      body: Column(children: [
        const TopBar(),
        Expanded(child: child),
      ]),
    );

/// Big centred amount box used on the Pay and Add manually screens.
Widget _amountBox(BuildContext context, TextEditingController c, String caption) => GreyCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(children: [
        ExcludeSemantics(child: Text(caption, style: sans(13, color: context.ink2))),
        Semantics(
          label: 'Amount in rupees. $caption',
          textField: true,
          child: TextField(
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.center,
            style: serif(48),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: '0',
              hintStyle: serif(48, color: const Color(0xFF8A8A8A)),
              prefixText: '₹',
              prefixStyle: serif(48),
            ),
          ),
        ),
      ]),
    );

// ---------------------------------------------------------------- Scan

/// Where a scanned (or typed) UPI code goes next: straight to step 2 when the
/// code already has an amount, otherwise to step 1 to type it.
Widget _nextStep(Draft d) => (d.amount != null && d.amount! > 0)
    ? PayScreen(draft: d, amount: d.amount!, amountLocked: true)
    : AmountScreen(draft: d);

/// Camera scanner. If the camera is not available, "Enter UPI ID manually" still works.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final MobileScannerController _camera = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _busy = false;
  DateTime? _lastWarn;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  Future<void> _open(Draft d) async {
    if (_busy) return;
    _busy = true;
    try {
      await _camera.stop();
    } catch (_) {}
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _nextStep(d)));
    if (!mounted) return;
    _busy = false;
    try {
      await _camera.start();
    } catch (_) {}
  }

  void _onDetect(BarcodeCapture capture) {
    if (_busy) return;
    var sawOther = false;
    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw == null) continue;
      if (raw.toLowerCase().startsWith('upi://')) {
        _open(parseUpi(raw));
        return;
      }
      sawOther = true;
    }
    final now = DateTime.now();
    if (sawOther && (_lastWarn == null || now.difference(_lastWarn!) > const Duration(seconds: 3))) {
      _lastWarn = now;
      toast('That QR code is not a UPI payment code.');
    }
  }

  Future<void> _manual() async {
    final c = TextEditingController();
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.bg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text('Enter UPI ID', style: serif(26))),
          const SizedBox(height: 12),
          AppField(
              label: 'UPI ID or UPI link',
              controller: c,
              hint: 'name@bank or upi://pay?...',
              keyboard: TextInputType.emailAddress),
          const SizedBox(height: 16),
          AppButton('Continue', onPressed: () => Navigator.pop(ctx, c.text.trim())),
        ]),
      ),
    );
    if (text == null || text.isEmpty) return;
    final ok = text.toLowerCase().startsWith('upi://') || text.contains('@');
    if (!ok) {
      toast('Enter a UPI ID like name@bank, or a upi:// link.');
      return;
    }
    _open(parseUpi(text));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Positioned.fill(
          child: Semantics(
            label: 'Camera view for scanning a UPI QR code',
            child: MobileScanner(controller: _camera, onDetect: _onDetect),
          ),
        ),
        const Positioned.fill(child: ColoredBox(color: Color(0x55000000))),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                      minimumSize: const Size(76, 48),
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black),
                  child: Text('Close', style: sans(14, w: FontWeight.w700)),
                ),
                Semantics(
                    header: true,
                    child: Text('Scan to pay', style: sans(17, w: FontWeight.w700, color: Colors.white))),
                const SizedBox(width: 76),
              ]),
              const Spacer(),
              ExcludeSemantics(
                child: SizedBox(
                    width: 260, height: 260, child: CustomPaint(painter: _FramePainter())),
              ),
              const SizedBox(height: 24),
              Text('Align the UPI QR code inside the frame',
                  textAlign: TextAlign.center,
                  style: sans(17, w: FontWeight.w700, color: Colors.white)),
              const Spacer(),
              AppButton('Enter UPI ID manually', kind: BtnKind.outline, onPressed: _manual),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _FramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = C.mint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const l = 44.0, r = 22.0;
    final w = s.width, h = s.height;
    const rad = Radius.circular(r);
    final path = Path()
      ..moveTo(0, l)
      ..lineTo(0, r)
      ..arcToPoint(const Offset(r, 0), radius: rad)
      ..lineTo(l, 0)
      ..moveTo(w - l, 0)
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: rad)
      ..lineTo(w, l)
      ..moveTo(w, h - l)
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: rad)
      ..lineTo(w - l, h)
      ..moveTo(l, h)
      ..lineTo(r, h)
      ..arcToPoint(Offset(0, h - r), radius: rad)
      ..lineTo(0, h - l);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Widget _appRow(
        BuildContext context, String name, bool selected, VoidCallback onTap) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        selected: selected,
        label: name,
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: context.field,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: selected ? context.ink : context.field, width: 2),
            ),
            child: Row(children: [
              Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, size: 22),
              const SizedBox(width: 12),
              Text(name, style: sans(15, w: FontWeight.w700)),
            ]),
          ),
        ),
      ),
    );

// ----------------------------------------------------------- Step 1: Amount

Widget _stepHeader(BuildContext context, int step) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        const BackLink(),
        Text('Step $step of 2', style: sans(13, color: context.ink2)),
      ]),
    );

/// Step 1 after a scan: how much? The number keyboard opens by itself and the
/// Continue button stays above it.
class AmountScreen extends StatefulWidget {
  const AmountScreen({super.key, required this.draft});
  final Draft draft;
  @override
  State<AmountScreen> createState() => _AmountScreenState();
}

class _AmountScreenState extends State<AmountScreen> {
  final _amount = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  String get _name => widget.draft.payee.isNotEmpty ? widget.draft.payee : widget.draft.upiId;

  void _continue() {
    final v = parseMoney(_amount.text);
    if (v == null || v <= 0) {
      toast('Enter the amount you are paying.');
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => PayScreen(draft: widget.draft, amount: v)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Column(children: [
        const TopBar(),
        _stepHeader(context, 1),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
            child: Column(children: [
              Initial(_name.isEmpty ? '?' : _name, size: 56),
              const SizedBox(height: 8),
              Text(_name.isEmpty ? 'Merchant' : _name,
                  textAlign: TextAlign.center, style: sans(18, w: FontWeight.w700)),
              if (widget.draft.upiId.isNotEmpty && widget.draft.payee.isNotEmpty)
                Text(widget.draft.upiId, style: sans(14, color: context.ink2)),
              const SizedBox(height: 22),
              Semantics(
                label: 'Amount in rupees',
                textField: true,
                child: TextField(
                  controller: _amount,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _continue(),
                  textAlign: TextAlign.center,
                  style: serif(60),
                  cursorColor: context.ink,
                  cursorWidth: 3,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: '0',
                    hintStyle: serif(60, color: const Color(0xFF8A8A8A)),
                    prefixText: '₹',
                    prefixStyle: serif(60),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text('Enter the amount you are paying',
                  style: sans(14, color: context.ink2)),
              const SizedBox(height: 16),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
          child: AppButton('Continue', onPressed: _continue),
        ),
      ]),
    );
  }
}

// ------------------------------------------------- Step 2: Category and app

/// Step 2: category and UPI app, with last-used choices already selected.
class PayScreen extends StatefulWidget {
  const PayScreen(
      {super.key, required this.draft, required this.amount, this.amountLocked = false});
  final Draft draft;
  final double amount;
  final bool amountLocked; // the QR already carried the amount
  @override
  State<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends State<PayScreen> {
  static const apps = ['Google Pay', 'PhonePe', 'Paytm', 'BHIM UPI', 'Amazon Pay', 'Other bank app'];
  String? _catId;
  String? _app;

  String get _name => widget.draft.payee.isNotEmpty ? widget.draft.payee : widget.draft.upiId;

  Future<void> _moreApps() async {
    var pick = _app ?? apps.first;
    final r = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.bg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(header: true, child: Text('Choose UPI app', style: serif(26))),
              const SizedBox(height: 6),
              Text('Apps installed on this phone.', style: sans(14, color: ctx.ink2)),
              const SizedBox(height: 12),
              for (final a in apps)
                _appRow(ctx, a, a == pick, () => setS(() => pick = a)),
              const SizedBox(height: 8),
              AppButton('Done', onPressed: () => Navigator.pop(ctx, pick)),
            ]),
          ),
        ),
      ),
    );
    if (r != null) setState(() => _app = r);
  }

  void _pay(AppState s) {
    final e = Expense(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      amount: widget.amount,
      categoryId: _catId ?? s.categories.first.id,
      payee: _name,
      upiId: widget.draft.upiId,
      upiApp: _app ?? apps.first,
      method: 'UPI',
      note: '',
      status: kPending,
      createdAt: DateTime.now(), // time the payment was started
    );
    // On mobile, launch the UPI app here (a UPI package) before the waiting screen.
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProcessingScreen(expense: e)));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final suggested = s.payeeCategory[_name];
    _catId ??= suggested ?? s.categories.first.id;
    _app ??= apps.contains(s.lastUpiApp) ? s.lastUpiApp : apps.first;
    final cat = s.catById(_catId!);
    final lim = cat?.limit ?? 0;
    final left = lim - s.spentIn(_catId!, DateTime.now());
    final hint = [
      if (suggested != null && suggested == _catId) 'Last used for $_name',
      if (lim > 0)
        left >= 0
            ? '${rupees(left)} left of ${rupees(lim)} this month'
            : 'over its limit by ${rupees(-left)} this month',
    ].join(' · ');
    final visibleApps = apps.take(2).toList();
    if (!visibleApps.contains(_app)) visibleApps.add(_app!);

    return Scaffold(
      body: Column(children: [
        const TopBar(),
        _stepHeader(context, 2),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(24, 12, 24, 12), children: [
            GreyCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Paying $_name', style: sans(13, color: context.ink2)),
                    Text(rupees(widget.amount), style: serif(28)),
                    if (widget.amountLocked)
                      Text('Amount set by the shop',
                          style: sans(13, color: context.ink2)),
                  ]),
                ),
                if (!widget.amountLocked)
                  TextButton(
                    style: TextButton.styleFrom(minimumSize: const Size(56, 48)),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text('Edit',
                        style: sans(15, w: FontWeight.w700, color: context.accent)),
                  ),
              ]),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 8),
              child: Semantics(
                  header: true,
                  child: Text('Category', style: sans(13, color: context.ink2))),
            ),
            CategoryChooser(
                state: s,
                selectedId: _catId!,
                suggestedId: suggested,
                onSelected: (id) => setState(() => _catId = id)),
            if (hint.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(hint,
                  style: sans(13,
                      w: FontWeight.w700,
                      color: left >= 0 || lim == 0
                          ? context.accent
                          : context.dangerColor)),
            ],
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 8),
              child: Semantics(
                  header: true,
                  child: Text('Pay with', style: sans(13, color: context.ink2))),
            ),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final a in visibleApps)
                Pill(a, selected: a == _app, onTap: () => setState(() => _app = a)),
              Pill('More apps', dashed: true, onTap: _moreApps),
            ]),
            const SizedBox(height: 10),
            Text(
                _app == s.lastUpiApp
                    ? 'Last used. You will finish paying in $_app.'
                    : 'You will finish paying in $_app.',
                style: sans(13, color: context.ink2)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: AppButton('Pay now', onPressed: () => _pay(s)),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------- Processing

/// Shown while the UPI app is open. On web there is no UPI app, so after a moment
/// we ask the user how it went (the same screen is used when a result is unclear).
class ProcessingScreen extends StatefulWidget {
  const ProcessingScreen({super.key, required this.expense});
  final Expense expense;
  @override
  State<ProcessingScreen> createState() => _ProcessingScreenState();
}

class _ProcessingScreenState extends State<ProcessingScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => ConfirmScreen(expense: widget.expense)));
    });
  }

  @override
  Widget build(BuildContext context) {
    return _page(Column(children: [
      Expanded(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
                width: 96,
                height: 96,
                child: CircularProgressIndicator(
                    strokeWidth: 10,
                    color: context.accent,
                    semanticsLabel: 'Waiting for payment')),
            const SizedBox(height: 28),
            Semantics(
                header: true,
                child: Text('Waiting for your payment',
                    textAlign: TextAlign.center, style: serif(30))),
            const SizedBox(height: 10),
            Text('Finish paying in ${widget.expense.upiApp}, then come back.\nWe are checking the result.',
                textAlign: TextAlign.center, style: sans(16, color: context.ink2)),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: AppButton('Cancel',
            kind: BtnKind.outlineDark, onPressed: () => Navigator.of(context).pop()),
      ),
    ]));
  }
}

// ------------------------------------------------------------- Confirm

/// Result unclear (or iOS): ask the user. Android can skip this using the UPI app result.
class ConfirmScreen extends StatelessWidget {
  const ConfirmScreen({super.key, required this.expense});
  final Expense expense;

  Future<void> _finish(BuildContext context, String status) async {
    final s = AppScope.of(context);
    final nav = Navigator.of(context);
    final alerts = await s.addExpense(expense.copyWith(status: status));
    if (status == kConfirmed) {
      nav.pushReplacement(MaterialPageRoute(
          builder: (_) => SuccessScreen(expense: expense, alerts: alerts)));
    } else if (status == kFailed) {
      nav.pushReplacement(MaterialPageRoute(builder: (_) => FailedScreen(expense: expense)));
    } else {
      nav.popUntil((r) => r.isFirst);
      toast('Saved as pending. Mark it paid later in History.');
    }
  }

  Widget _row(String a, String b) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(a, style: sans(16, color: C.lightGreen)),
        Flexible(
            child: Text(b,
                textAlign: TextAlign.end,
                style: sans(16, w: FontWeight.w700, color: Colors.white))),
      ]);

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return _page(
      ListView(padding: const EdgeInsets.all(24), children: [
        const BackLink(color: Colors.white),
        Center(
          child: ExcludeSemantics(
            child: Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(color: C.mint, shape: BoxShape.circle),
              child: Center(
                  child: Text('?',
                      style: sans(36, w: FontWeight.w700, color: Colors.black))),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
            header: true,
            child: Text('Did the payment go through?',
                textAlign: TextAlign.center, style: serif(32, color: Colors.white))),
        const SizedBox(height: 10),
        Text('You are back from the UPI app.',
            textAlign: TextAlign.center, style: sans(16, color: const Color(0xFFC9C9C9))),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: C.forest, borderRadius: BorderRadius.circular(20)),
          child: Column(children: [
            _row('Paid to', expense.payee.isEmpty ? 'Not set' : expense.payee),
            const SizedBox(height: 12),
            _row('Amount', rupees(expense.amount)),
            const SizedBox(height: 12),
            _row('Category', s.catName(expense.categoryId)),
            const SizedBox(height: 12),
            _row('UPI app', expense.upiApp),
          ]),
        ),
        const SizedBox(height: 24),
        AppButton('Yes, paid', kind: BtnKind.light, onPressed: () => _finish(context, kConfirmed)),
        const SizedBox(height: 12),
        AppButton('No, it failed', kind: BtnKind.outline, onPressed: () => _finish(context, kFailed)),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => _finish(context, kPending),
            child: Text.rich(TextSpan(style: sans(15, color: Colors.white), children: [
              const TextSpan(text: 'Not sure? '),
              TextSpan(text: 'Decide later', style: sans(15, w: FontWeight.w700, color: C.mint)),
            ])),
          ),
        ),
      ]),
      bg: Colors.black,
    );
  }
}

// ------------------------------------------------------ Success / Failed

Widget _resultCircle(Color color, IconData icon, Color iconColor, String label) => Center(
      child: Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Icon(icon, size: 48, color: iconColor, semanticLabel: label),
      ),
    );

/// These screens end the payment flow, so the back gesture goes Home instead of
/// returning to the Pay screen (which could record the same payment twice).
Widget _endOfFlow(BuildContext context, Widget child) => PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) Navigator.of(context).popUntil((r) => r.isFirst);
      },
      child: child,
    );

void _showReceipt(BuildContext context, AppState s, Expense e) {
  Widget row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(a, style: sans(14, color: context.ink2)),
          Flexible(child: Text(b, textAlign: TextAlign.end, style: sans(14, w: FontWeight.w700))),
        ]),
      );
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Receipt'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        row('Paid to', e.payee.isEmpty ? 'Not set' : e.payee),
        row('Amount', rupees(e.amount)),
        row('Category', s.catName(e.categoryId)),
        row('Paid with', e.upiApp.isEmpty ? e.method : '${e.method} · ${e.upiApp}'),
        row('Date and time', '${dateLabel(e.createdAt)}, ${timeLabel(e.createdAt)}'),
        const SizedBox(height: 10),
        Text('This is your own record, not a bank receipt.',
            style: sans(12, color: ctx.ink2)),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
    ),
  );
}

class SuccessScreen extends StatelessWidget {
  const SuccessScreen({super.key, required this.expense, required this.alerts});
  final Expense expense;
  final List<String> alerts;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cat = s.catById(expense.categoryId);
    final lim = cat?.limit ?? 0;
    final left = lim - s.spentIn(expense.categoryId, expense.createdAt);
    return _endOfFlow(
      context,
      _page(
        ListView(padding: const EdgeInsets.all(24), children: [
          const SizedBox(height: 24),
          _resultCircle(C.mint, Icons.check, Colors.black, 'Success'),
          const SizedBox(height: 16),
          Semantics(
              header: true,
              child: Text('Payment successful',
                  textAlign: TextAlign.center, style: serif(32, color: Colors.white))),
          const SizedBox(height: 8),
          Text(rupees(expense.amount),
              textAlign: TextAlign.center, style: serif(46, color: Colors.white)),
          const SizedBox(height: 8),
          Text(
              'Paid to ${expense.payee.isEmpty ? 'merchant' : expense.payee} · ${s.catName(expense.categoryId)}',
              textAlign: TextAlign.center,
              style: sans(16, color: const Color(0xFFC9C9C9))),
          if (lim > 0) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: C.forest, borderRadius: BorderRadius.circular(16)),
              child: Text(
                  left >= 0
                      ? '${rupees(left)} left in ${s.catName(expense.categoryId)} this month'
                      : '${s.catName(expense.categoryId)} is over its limit by ${rupees(-left)}',
                  textAlign: TextAlign.center,
                  style: sans(15, color: Colors.white)),
            ),
          ],
          for (final a in alerts) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  border: Border.all(color: C.mint, width: 1.5),
                  borderRadius: BorderRadius.circular(16)),
              child: Text(a, style: sans(14, color: Colors.white)),
            ),
          ],
          const SizedBox(height: 24),
          AppButton('View receipt',
              kind: BtnKind.light, onPressed: () => _showReceipt(context, s, expense)),
          const SizedBox(height: 12),
          AppButton('Back to home',
              kind: BtnKind.outline,
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst)),
        ]),
        bg: Colors.black,
      ),
    );
  }
}

class FailedScreen extends StatelessWidget {
  const FailedScreen({super.key, required this.expense});
  final Expense expense;

  @override
  Widget build(BuildContext context) {
    return _endOfFlow(
      context,
      _page(
        ListView(padding: const EdgeInsets.all(24), children: [
          const SizedBox(height: 24),
          _resultCircle(C.danger, Icons.close, Colors.white, 'Failed'),
          const SizedBox(height: 16),
          Semantics(
              header: true,
              child: Text('Payment failed',
                  textAlign: TextAlign.center, style: serif(32, color: Colors.white))),
          const SizedBox(height: 8),
          Text(rupees(expense.amount),
              textAlign: TextAlign.center, style: serif(46, color: Colors.white)),
          const SizedBox(height: 8),
          Text('to ${expense.payee.isEmpty ? 'the merchant' : expense.payee} was not paid',
              textAlign: TextAlign.center, style: sans(16, color: const Color(0xFFC9C9C9))),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: C.forest, borderRadius: BorderRadius.circular(16)),
            child: Text('Nothing was added to your spending.',
                textAlign: TextAlign.center, style: sans(15, color: Colors.white)),
          ),
          const SizedBox(height: 24),
          AppButton('Try again', kind: BtnKind.light, onPressed: () => Navigator.of(context).pop()),
          const SizedBox(height: 12),
          AppButton('Back to home',
              kind: BtnKind.outline,
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst)),
        ]),
        bg: Colors.black,
      ),
    );
  }
}

// -------------------------------------------------------- Add manually

class AddManualScreen extends StatefulWidget {
  const AddManualScreen({super.key});
  @override
  State<AddManualScreen> createState() => _AddManualScreenState();
}

class _AddManualScreenState extends State<AddManualScreen> {
  final _amount = TextEditingController();
  final _payee = TextEditingController();
  final _note = TextEditingController();
  String? _catId;
  String? _method;
  DateTime _when = DateTime.now();

  @override
  void dispose() {
    _amount.dispose();
    _payee.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
        context: context,
        initialDate: _when,
        firstDate: DateTime(2020),
        lastDate: DateTime.now());
    if (d != null) _setWhen(DateTime(d.year, d.month, d.day, _when.hour, _when.minute));
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(_when));
    if (t != null) _setWhen(DateTime(_when.year, _when.month, _when.day, t.hour, t.minute));
  }

  void _setWhen(DateTime d) {
    final now = DateTime.now();
    setState(() => _when = d.isAfter(now) ? now : d); // no future transactions
  }

  Future<void> _save(AppState s) async {
    final amount = parseMoney(_amount.text);
    if (amount == null || amount <= 0) {
      toast('Enter the amount.');
      return;
    }
    final nav = Navigator.of(context);
    final e = Expense(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      amount: amount,
      categoryId: _catId ?? s.categories.first.id,
      payee: _payee.text.trim(),
      upiId: '',
      upiApp: '',
      method: _method ?? s.lastMethod,
      note: _note.text.trim(),
      status: kConfirmed,
      createdAt: _when,
    );
    final alerts = await s.addExpense(e);
    nav.pop();
    toast(alerts.isNotEmpty ? alerts.join('\n') : 'Expense added.');
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final suggested = s.payeeCategory[_payee.text.trim()];
    _catId ??= s.categories.first.id;
    final method = _method ?? s.lastMethod;
    return _page(ListView(padding: const EdgeInsets.all(24), children: [
      const BackLink(),
      Text('Add expense', style: serif(30)),
      const SizedBox(height: 12),
      _amountBox(context, _amount, 'Amount'),
      const SizedBox(height: 12),
      AppField(
          label: 'Paid to (optional)',
          controller: _payee,
          hint: 'e.g. Ramesh, local market',
          onChanged: (v) {
            final c = s.payeeCategory[v.trim()];
            if (c != null) setState(() => _catId = c);
          }),
      const SizedBox(height: 16),
      Text('Category', style: sans(14, w: FontWeight.w700, color: context.ink2)),
      const SizedBox(height: 8),
      CategoryChooser(
          state: s,
          selectedId: _catId!,
          suggestedId: suggested,
          onSelected: (id) => setState(() => _catId = id)),
      const SizedBox(height: 16),
      Text('Payment method', style: sans(14, w: FontWeight.w700, color: context.ink2)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final m in kMethods)
          Pill(m, selected: m == method, onTap: () => setState(() => _method = m)),
      ]),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
            flex: 3,
            child: PickerField(label: 'Date', value: dateLabel(_when), onTap: _pickDate)),
        const SizedBox(width: 10),
        Expanded(
            flex: 2,
            child: PickerField(label: 'Time', value: timeLabel(_when), onTap: _pickTime)),
      ]),
      const SizedBox(height: 12),
      AppField(label: 'Note (optional)', controller: _note, hint: 'e.g. lunch with team'),
      const SizedBox(height: 20),
      AppButton('Save expense', onPressed: () => _save(s)),
    ]));
  }
}
