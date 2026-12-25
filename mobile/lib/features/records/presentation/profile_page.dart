import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/json.dart';
import '../../../core/contracts/record_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/phone.dart';
import '../../../core/widgets/app_dropdown.dart';
import '../../../core/widgets/birth_field.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../data/records_repository.dart';

const _bloodTypes = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

/// The same list as on the website. The server keeps the English name.
const _areas = [
  LocalizedText(en: 'Maadi', ar: 'المعادي'),
  LocalizedText(en: 'Nasr City', ar: 'مدينة نصر'),
  LocalizedText(en: 'Heliopolis', ar: 'مصر الجديدة'),
  LocalizedText(en: 'Sheikh Zayed', ar: 'الشيخ زايد'),
  LocalizedText(en: 'New Cairo', ar: 'القاهرة الجديدة'),
];

/// Entries separated by commas, in Arabic or English.
List<String> splitEntries(String text) => [
  for (final entry in text.split(RegExp('[,،]')))
    if (entry.trim().isNotEmpty) entry.trim(),
];

/// The new name in this language. Sign-up stores one name for both languages, so then both change.
LocalizedText renamed(LocalizedText old, String name, String languageCode) {
  final isSame = old.en == old.ar;
  return LocalizedText(en: isSame || languageCode != 'ar' ? name : old.en, ar: isSame || languageCode == 'ar' ? name : old.ar);
}

/// The patient's own details, which their doctors see too.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(L10n.of(context).profileTitle)),
    body: SafeArea(
      child: LoadView<ProfileDto>(
        load: context.read<RecordsRepository>().profile,
        builder: (context, profile, _) => BlocProvider(create: (_) => SubmitCubit(), child: _ProfileForm(profile)),
      ),
    ),
  );
}

class _ProfileForm extends StatefulWidget {
  const _ProfileForm(this.profile);

  final ProfileDto profile;

  @override
  State<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<_ProfileForm> {
  final _form = GlobalKey<FormState>();
  late final ProfileDto _old = widget.profile;
  late final String _language = L10n.of(context).localeName;
  late final _name = TextEditingController(text: _old.name.of(_language));
  late final _phone = TextEditingController(text: _old.phone);
  late final _allergies = TextEditingController(text: _old.allergies.join(', '));
  late final _chronic = TextEditingController(text: _old.chronic.join(', '));
  late DateTime _birth = _old.dateOfBirth;
  late String _area = _old.area ?? '';
  late String _blood = _old.bloodType ?? '';

  @override
  void dispose() {
    for (final c in [_name, _phone, _allergies, _chronic]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final records = context.read<RecordsRepository>();
    final saved = await context.read<SubmitCubit>().run(
      () => records.saveProfile(
        name: renamed(_old.name, _name.text.trim(), _language),
        dateOfBirth: _birth,
        phone: _phone.text,
        area: _area,
        bloodType: _blood,
        allergies: splitEntries(_allergies.text),
        chronic: splitEntries(_chronic.text),
      ),
    );
    if (saved && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(L10n.of(context).profileSaved)));
  }

  /// The server takes at most 50 entries of 200 characters.
  String? _checkEntries(String? text) {
    final entries = splitEntries(text!);
    return entries.length > 50 || entries.any((e) => e.length > 200) ? L10n.of(context).entriesTooLong : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    Widget entries(String label, TextEditingController controller) => LabeledField(
      label: label,
      child: TextFormField(
        controller: controller,
        minLines: 1,
        maxLines: 3,
        decoration: InputDecoration(hintText: l10n.separateWithCommas),
        validator: _checkEntries,
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            LabeledField(
              label: l10n.fullName,
              child: TextFormField(
                controller: _name,
                maxLength: 200,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.person_outline), counterText: ''),
                validator: (v) => v!.trim().isEmpty ? l10n.fullNameRequired : null,
              ),
            ),
            LabeledField(
              label: l10n.phone,
              child: TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                autofillHints: const [AutofillHints.telephoneNumber],
                decoration: const InputDecoration(prefixIcon: Icon(Icons.phone_outlined)),
                validator: (v) => v!.trim().isEmpty || isPhone(v) ? null : l10n.phoneInvalid,
              ),
            ),
            BirthField(value: _birth, onChanged: (v) => _birth = v),
            AppDropdown<String>(
              label: l10n.area,
              value: _area,
              // The clinic may have written another area.
              items: ['', for (final a in _areas) a.en, if (_area.isNotEmpty && !_areas.any((a) => a.en == _area)) _area],
              itemLabel: (key) => key.isEmpty ? l10n.notSet : _areas.where((a) => a.en == key).firstOrNull?.of(_language) ?? key,
              onChanged: (v) => _area = v!,
            ),
            AppDropdown<String>(
              label: l10n.bloodType,
              value: _blood,
              items: const ['', ..._bloodTypes],
              // Kept in order inside Arabic text.
              itemLabel: (type) => type.isEmpty ? l10n.notSet : '\u2066$type\u2069',
              onChanged: (v) => _blood = v!,
            ),
            entries(l10n.allergies, _allergies),
            entries(l10n.chronicConditions, _chronic),
            const SizedBox.shrink(),
            SubmitButton(label: l10n.save, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
