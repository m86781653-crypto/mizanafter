export const taizDistrictNames = [
  'المسراخ', 'المعافر', 'المواسط', 'الشمايتين', 'صبر الموادم', 'التعزية', 'مقبنة',
  'شرعب الرونة', 'شرعب السلام', 'جبل حبشي', 'مشرعة وحدنان', 'ماوية', 'خدير', 'الصلو',
  'حيفان', 'سامع', 'الوازعية', 'موزع', 'المخا', 'ذباب', 'القاهرة', 'المظفر', 'صالة',
] as const;

const spellings = [
  'Al-Misrakh', 'Al-Ma’afer', 'Al-Mawasit', 'Ash-Shamayatayn', 'Sabir Al-Mawadim',
  'At-Ta’iziyah', 'Maqbanah', 'Shar’ab Ar-Rawnah', 'Shar’ab As-Salam', 'Jabal Habashi',
  'Mashra’a Wa Hadnan', 'Mawiyah', 'Khadir', 'As-Silw', 'Hayfan', 'Sami’', 'Al-Wazi’iyah',
  'Mawza’', 'Al-Makha', 'Dhubab', 'Al-Qahirah', 'Al-Mudhaffar', 'Salah',
];

export function suggestEnglishProjectName(arabic: string) {
  const place = arabic.trim().replace(/^مشروع\s+(?:مياه\s+)?/, '').trim();
  if (!place) return '';
  const known = taizDistrictNames.findIndex(name => name === place);
  const romanized = known >= 0 ? spellings[known] : Array.from(place, ch =>
    ({
      أ:'a', إ:'i', آ:'a', ا:'a', ب:'b', ت:'t', ث:'th', ج:'j', ح:'h', خ:'kh', د:'d', ذ:'dh',
      ر:'r', ز:'z', س:'s', ش:'sh', ص:'s', ض:'d', ط:'t', ظ:'z', ع:'a', غ:'gh',
      ف:'f', ق:'q', ك:'k', ل:'l', م:'m', ن:'n', ه:'h', و:'w', ي:'y', ى:'a', ة:'ah', ء:'’', ؤ:'w', ئ:'y',
    } as Record<string, string>)[ch] ?? ch.replace(/[\u064B-\u065F\u0640]/g, '')
  ).join('').replace(/\b[a-z]/g, ch => ch.toUpperCase());
  return `${romanized} Water Project`;
}
