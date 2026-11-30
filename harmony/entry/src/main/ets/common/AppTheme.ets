export enum AppThemeMode {
  FOLLOW_SYSTEM = 0,
  LIGHT = 1,
  DARK = 2
}

export class AppTheme {
  static readonly ACCENT: string = '#EB6238';

  static bg(dark: boolean): string {
    return dark ? '#0F1218' : '#F7F8FB';
  }

  static surface(dark: boolean): string {
    return dark ? '#181C24' : '#FFFFFF';
  }

  static elevated(dark: boolean): string {
    return dark ? '#232936' : '#EDF0F5';
  }

  static ink(dark: boolean): string {
    return dark ? '#ECEFF4' : '#242B37';
  }

  static muted(dark: boolean): string {
    return dark ? '#949EB0' : '#697386';
  }

  static border(dark: boolean): string {
    return dark ? '#262C36' : '#E9ECF0';
  }

  static divider(dark: boolean): string {
    return dark ? '#232833' : '#F0F2F5';
  }

  static accentText(dark: boolean): string {
    return dark ? '#FF8E6B' : '#BD451F';
  }

  static cainiaoButton(dark: boolean): string {
    return dark ? '#1B71DF' : '#0668DE';
  }
}
