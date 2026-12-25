import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/money.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_dropdown.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../../clinic/data/catalogue_repository.dart';
import '../data/booking_repository.dart';
import 'slot_picker.dart';

typedef _Offer = ({List<SpecialtyDto> specialties, List<BranchDto> branches, List<DoctorDto> doctors});

/// Specialty, branch, doctor, then a time, which is reserved for ten minutes.
class BookingPage extends StatelessWidget {
  const BookingPage({super.key, this.specialtyKey, this.conversationId, this.doctorId});

  final String? specialtyKey;

  /// Set when the patient already chose a doctor.
  final String? doctorId;

  /// Set when a doctor asked for this visit. The specialty is then fixed.
  final String? conversationId;

  @override
  Widget build(BuildContext context) {
    final catalogue = context.read<CatalogueRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(L10n.of(context).bookTitle)),
      body: SafeArea(
        child: LoadView<_Offer>(
          load: () async {
            final (specialties, branches, doctors) = await _all(catalogue);
            return (
              specialties: [...specialties.where((s) => s.isActive && s.isBookable)],
              branches: [...branches.where((b) => b.isActive)],
              doctors: [...doctors.where((d) => d.isActive)],
            );
          },
          builder: (context, offer, _) => BlocProvider(
            create: (_) => SubmitCubit(),
            child: _Form(offer: offer, specialtyKey: specialtyKey, conversationId: conversationId, doctorId: doctorId),
          ),
        ),
      ),
    );
  }

  static Future<(List<SpecialtyDto>, List<BranchDto>, List<DoctorDto>)> _all(CatalogueRepository c) async {
    try {
      return await (c.specialties(), c.branches(), c.doctors()).wait;
    } on ParallelWaitError<Object?, (AsyncError?, AsyncError?, AsyncError?)> catch (e) {
      final (a, b, d) = e.errors;
      throw (a ?? b ?? d)!.error;
    }
  }
}

class _Form extends StatefulWidget {
  const _Form({required this.offer, this.specialtyKey, this.conversationId, this.doctorId});

  final _Offer offer;
  final String? specialtyKey;
  final String? conversationId;
  final String? doctorId;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  late SpecialtyDto? _specialty = widget.offer.specialties.where((s) => s.key == widget.specialtyKey).firstOrNull;
  late final DoctorDto? _wanted = widget.offer.doctors.where((d) => d.id == widget.doctorId).firstOrNull;
  late BranchDto? _branch = _firstBranch();
  late DoctorDto? _doctor = _doctors.where((d) => d.id == _wanted?.id).firstOrNull;
  DateTime? _startsAt;
  final _retry = ValueNotifier(0);

  @override
  void dispose() {
    _retry.dispose();
    super.dispose();
  }

  /// The only branch, or the first one where the wanted doctor works.
  BranchDto? _firstBranch() {
    final branches = widget.offer.branches;
    if (branches.length == 1) return branches.single;
    return branches.where((b) => _wanted?.schedules.any((s) => s.branchId == b.id) ?? false).firstOrNull;
  }

  List<DoctorDto> get _doctors => [
    for (final d in widget.offer.doctors)
      if (d.specialtyKeys.contains(_specialty?.key) && d.schedules.any((s) => s.branchId == _branch?.id)) d,
  ];

  /// After another specialty or branch, only a choice that is still possible stays.
  void _choose(VoidCallback change) => setState(() {
    change();
    _doctor = _doctors.length == 1 ? _doctors.single : null;
    _startsAt = null;
  });

  Future<void> _reserve() async {
    final booking = context.read<BookingRepository>();
    final submit = context.read<SubmitCubit>();
    String? id;
    final reserved = await submit.run(() async {
      final visit = await booking.hold(
        doctorId: _doctor!.id,
        specialtyKey: _specialty!.key,
        branchId: _branch!.id,
        startsAt: _startsAt!,
        conversationId: widget.conversationId,
      );
      id = visit.id;
    });
    if (!mounted) return;
    if (reserved) return context.go('/patient/appointments/pay/$id');
    if (submit.state.failure?.kind == FailureKind.conflict) {
      setState(() => _startsAt = null);
      _retry.value++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final language = l10n.localeName;
    final doctors = _doctors;
    const gap = SizedBox(height: 16);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.conversationId != null) ...[Note(l10n.bookLinked), gap],
        AppDropdown<SpecialtyDto>(
          label: l10n.specialty,
          value: _specialty,
          items: widget.offer.specialties,
          itemLabel: (s) => s.name.of(language),
          onChanged: widget.conversationId != null && _specialty != null ? null : (s) => _choose(() => _specialty = s),
        ),
        gap,
        AppDropdown<BranchDto>(
          label: l10n.branch,
          value: _branch,
          items: widget.offer.branches,
          itemLabel: (b) => b.name.of(language),
          onChanged: (b) => _choose(() => _branch = b),
        ),
        if (_specialty != null && _branch != null) ...[
          gap,
          if (doctors.isEmpty)
            Text(l10n.noDoctors, style: TextStyle(color: context.nabd.muted))
          else
            AppDropdown<DoctorDto>(
              key: ValueKey((_specialty!.key, _branch!.id)),
              label: l10n.doctor,
              value: _doctor,
              items: doctors,
              itemLabel: (d) => '${d.name.of(language)} · ${d.fee == 0 ? l10n.free : money(d.fee, d.currency, language)}',
              onChanged: (d) => setState(() {
                _doctor = d;
                _startsAt = null;
              }),
            ),
        ],
        if (_doctor case final doctor?) ...[
          gap,
          SlotPicker(
            key: ValueKey((doctor.id, _branch!.id)),
            doctorId: doctor.id,
            branchId: _branch!.id,
            selected: _startsAt,
            onChanged: (at) => setState(() => _startsAt = at),
            refresh: _retry,
          ),
          gap,
          SubmitButton(label: l10n.reserveTime, onPressed: _startsAt == null ? null : _reserve),
        ],
      ],
    );
  }
}
