using Nabd.Domain.Catalogue;

namespace Nabd.Domain.Doctors;

public sealed class Doctor : TenantAggregate
{
    private readonly List<DoctorSpecialty> _specialties = [];
    private readonly List<DoctorSchedule> _schedules = [];

    private Doctor() { }

    public Guid UserId { get; private set; }
    public LocalizedText Name { get; private set; } = null!;
    public LocalizedText Title { get; private set; } = null!;
    public LocalizedText Bio { get; private set; } = null!;
    public int YearsOfExperience { get; private set; }
    public Money ConsultationFee { get; private set; } = null!;
    public bool IsActive { get; private set; } = true;
    public IReadOnlyCollection<DoctorSpecialty> Specialties => _specialties;
    public IReadOnlyCollection<DoctorSchedule> Schedules => _schedules;

    public static Result<Doctor> Create(Guid userId, LocalizedText name, LocalizedText title, LocalizedText bio, int yearsOfExperience, Money fee)
    {
        if (yearsOfExperience is < 0 or > 80) return Error.Validation("doctor.experience", "Enter valid years of experience.");
        return new Doctor { UserId = userId, Name = name, Title = title, Bio = bio, YearsOfExperience = yearsOfExperience, ConsultationFee = fee };
    }

    public Result Update(LocalizedText name, LocalizedText title, LocalizedText bio, int yearsOfExperience, Money fee)
    {
        if (yearsOfExperience is < 0 or > 80) return Error.Validation("doctor.experience", "Enter valid years of experience.");
        (Name, Title, Bio, YearsOfExperience, ConsultationFee) = (name, title, bio, yearsOfExperience, fee);
        return Result.Success();
    }

    public void SetActive(bool isActive) => IsActive = isActive;

    public bool PractisesIn(Guid specialtyId) => _specialties.Any(s => s.SpecialtyId == specialtyId);

    public void AssignSpecialty(Specialty specialty)
    {
        if (!PractisesIn(specialty.Id)) _specialties.Add(new DoctorSpecialty(Id, specialty.Id));
    }

    public void RemoveSpecialty(Guid specialtyId) => _specialties.RemoveAll(s => s.SpecialtyId == specialtyId);

    /// <summary>Times are in the clinic's time zone. A doctor cannot be in two places at once.</summary>
    public Result<DoctorSchedule> AddSchedule(Guid branchId, DayOfWeek day, TimeOnly start, TimeOnly end, int slotMinutes)
    {
        if (end <= start) return Error.Validation("schedule.times", "The end time must be after the start time.");
        if (slotMinutes is < 5 or > 240 || (end - start).TotalMinutes < slotMinutes)
            return Error.Validation("schedule.slot", "The slot length does not fit these hours.");
        if (_schedules.Any(s => s.Day == day && start < s.EndTime && s.StartTime < end))
            return Error.Conflict("schedule.overlap", "These hours overlap with another shift.");
        var schedule = new DoctorSchedule(Id, branchId, day, start, end, slotMinutes);
        _schedules.Add(schedule);
        return schedule;
    }

    public Result RemoveSchedule(Guid scheduleId) =>
        _schedules.RemoveAll(s => s.Id == scheduleId) > 0 ? Result.Success() : Error.NotFound("schedule.not_found", "Working hours not found.");
}

public sealed class DoctorSpecialty : TenantEntity
{
    private DoctorSpecialty() { }
    internal DoctorSpecialty(Guid doctorId, Guid specialtyId) => (DoctorId, SpecialtyId) = (doctorId, specialtyId);

    public Guid DoctorId { get; private set; }
    public Guid SpecialtyId { get; private set; }
}

public sealed class DoctorSchedule : TenantEntity
{
    private DoctorSchedule() { }

    internal DoctorSchedule(Guid doctorId, Guid branchId, DayOfWeek day, TimeOnly start, TimeOnly end, int slotMinutes) =>
        (DoctorId, BranchId, Day, StartTime, EndTime, SlotMinutes) = (doctorId, branchId, day, start, end, slotMinutes);

    public Guid DoctorId { get; private set; }
    public Guid BranchId { get; private set; }
    public DayOfWeek Day { get; private set; }
    public TimeOnly StartTime { get; private set; }
    public TimeOnly EndTime { get; private set; }
    public int SlotMinutes { get; private set; }

    /// <summary>Local start times. A last slot that would run past the end is left out.</summary>
    public IEnumerable<TimeOnly> SlotStarts()
    {
        var count = (int)((EndTime - StartTime).TotalMinutes / SlotMinutes);
        return Enumerable.Range(0, count).Select(i => StartTime.AddMinutes(i * SlotMinutes));
    }
}
