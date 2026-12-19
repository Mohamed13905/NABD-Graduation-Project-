namespace Nabd.Domain.Patients;

public enum Gender { Female, Male }
public enum ConditionKind { Allergy, Chronic, PastIllness, Surgery, FamilyHistory }

public sealed class Patient : TenantAggregate
{
    private static readonly string[] BloodTypes = ["A+", "A-", "B+", "B-", "AB+", "AB-", "O+", "O-"];
    private readonly List<PatientCondition> _conditions = [];

    private Patient() { }

    public Guid UserId { get; private set; }
    public LocalizedText Name { get; private set; } = null!;
    public DateOnly DateOfBirth { get; private set; }
    public Gender Gender { get; private set; }
    public PhoneNumber? Phone { get; private set; }
    public string? Area { get; private set; }
    public string? BloodType { get; private set; }
    public InsurancePolicy? Insurance { get; private set; }
    public IReadOnlyCollection<PatientCondition> Conditions => _conditions;

    public static Result<Patient> Create(Guid userId, LocalizedText name, DateOnly dateOfBirth, Gender gender, DateOnly today)
    {
        if (!IsBirthDate(dateOfBirth, today)) return Error.Validation("patient.birth_date", "Enter a valid date of birth.");
        return new Patient { UserId = userId, Name = name, DateOfBirth = dateOfBirth, Gender = gender };
    }

    /// <summary>Replaces the details of a sign-up that was never confirmed.</summary>
    public Result ReplaceRegistration(LocalizedText name, DateOnly dateOfBirth, Gender gender, DateOnly today)
    {
        if (!IsBirthDate(dateOfBirth, today)) return Error.Validation("patient.birth_date", "Enter a valid date of birth.");
        (Name, DateOfBirth, Gender) = (name, dateOfBirth, gender);
        return Result.Success();
    }

    public Result UpdateProfile(LocalizedText name, DateOnly dateOfBirth, PhoneNumber? phone, string? area, string? bloodType, DateOnly today)
    {
        if (!IsBirthDate(dateOfBirth, today)) return Error.Validation("patient.birth_date", "Enter a valid date of birth.");
        bloodType = Text.Clean(bloodType);
        if (bloodType is not null && !BloodTypes.Contains(bloodType)) return Error.Validation("patient.blood_type", "Choose a valid blood type.");
        (Name, DateOfBirth, Phone, Area, BloodType) = (name, dateOfBirth, phone, Text.Clean(area), bloodType);
        return Result.Success();
    }

    public void SetInsurance(InsurancePolicy? insurance) => Insurance = insurance;

    public Result<PatientCondition> AddCondition(ConditionKind kind, string name, string? notes)
    {
        if (Text.Clean(name) is not { } clean) return Error.Validation("condition.name", "Enter the condition.");
        if (_conditions.Any(c => c.Kind == kind && string.Equals(c.Name, clean, StringComparison.OrdinalIgnoreCase)))
            return Error.Conflict("condition.duplicate", "This condition is already recorded.");
        var condition = new PatientCondition(Id, kind, clean, Text.Clean(notes));
        _conditions.Add(condition);
        return condition;
    }

    /// <summary>Makes the list of one kind match these names. Existing entries keep their notes.</summary>
    public void SetConditions(ConditionKind kind, IEnumerable<string> names)
    {
        var wanted = names.Select(Text.Clean).OfType<string>().ToHashSet(StringComparer.OrdinalIgnoreCase);
        _conditions.RemoveAll(c => c.Kind == kind && !wanted.Contains(c.Name));
        foreach (var name in wanted) AddCondition(kind, name, null);
    }

    public Result RemoveCondition(Guid conditionId) =>
        _conditions.RemoveAll(c => c.Id == conditionId) > 0 ? Result.Success() : Error.NotFound("condition.not_found", "Condition not found.");

    private static bool IsBirthDate(DateOnly date, DateOnly today) => date <= today && date > today.AddYears(-130);
}

public sealed class PatientCondition : TenantEntity
{
    private PatientCondition() { }

    internal PatientCondition(Guid patientId, ConditionKind kind, string name, string? notes) =>
        (PatientId, Kind, Name, Notes) = (patientId, kind, name, notes);

    public Guid PatientId { get; private set; }
    public ConditionKind Kind { get; private set; }
    public string Name { get; private set; } = null!;
    public string? Notes { get; private set; }
}

public sealed class InsurancePolicy
{
    private InsurancePolicy() { }

    public string ProviderEn { get; private set; } = null!;
    public string ProviderAr { get; private set; } = null!;
    public string PolicyNumber { get; private set; } = null!;
    public int CoveragePercent { get; private set; }
    public DateOnly ValidUntil { get; private set; }

    public static Result<InsurancePolicy> Create(LocalizedText provider, string policyNumber, int coveragePercent, DateOnly validUntil)
    {
        if (Text.Clean(policyNumber) is not { } number) return Error.Validation("insurance.number", "Enter the policy number.");
        if (coveragePercent is < 0 or > 100) return Error.Validation("insurance.coverage", "Coverage must be from 0 to 100 percent.");
        return new InsurancePolicy { ProviderEn = provider.En, ProviderAr = provider.Ar, PolicyNumber = number, CoveragePercent = coveragePercent, ValidUntil = validUntil };
    }
}
