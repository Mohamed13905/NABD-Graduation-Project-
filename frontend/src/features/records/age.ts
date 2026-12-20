export function ageOf(dob: string, now = new Date()): number {
  const [y, m, d] = dob.split('-').map(Number);
  const beforeBirthday = now.getMonth() + 1 < m || (now.getMonth() + 1 === m && now.getDate() < d);
  return now.getFullYear() - y - (beforeBirthday ? 1 : 0);
}
