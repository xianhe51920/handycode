interface RegexMatchSpan {
  readonly full: string;
  readonly groups: string[];
  readonly start: number;
  readonly end: number;
}

export class PddBundleAdapter {
  static readonly VERSION: number = 3;

  private static readonly IDENTITY_HOOK_SRC: string =
    '(\\(0,[\\w$]+\\.p\\)\\(\\(function\\(\\)\\{([\\w$]+)\\(\\)\\}\\)\\))(,\\(0,[\\w$]+\\.jsxs\\)\\("div",\\{className:[\\w$]+\\(\\)\\["identification-code-container"\\])';
  private static readonly IDENTITY_OUTCOME_SRC: string =
    '(entry_source:[\\w$]+\\.idcode_entry_source\\|\\|"APP"\\}\\);case \\d+:)null!==\\(([\\w$]+)=([\\w$]+\\.sent)\\)(&&void 0!==\\2&&\\2\\.success\\?)';
  private static readonly REACT_HOOK_ALIAS_SRC: string =
    '\\(0,([\\w$]+)\\.(?:useCallback|useEffect|useState|useRef)\\)';

  private static readonly PARCELS_META_SRC: string =
    'refreshPage:\\(0,([\\w$]+)\\.useCallback\\)\\([\\s\\S]{0,400}?\\}\\(\\),[\\w$]+=[\\w$]+\\.refreshing,([\\w$]+)=[\\w$]+\\.refreshPage';
  private static readonly PARCELS_RETURN_SRC: string =
    'return\\[4,3\\]\\.includes\\([^)]+\\)\\?';
  private static readonly PARCELS_OUTCOME_SRC: string =
    '(queryStationPackageInfo\\(\\{[^}]+\\}\\);case \\d+:if\\()null===\\(([\\w$]+)=([\\w$]+\\.sent)\\)(\\|\\|void 0===\\2\\|\\|!\\2\\.success\\)\\{)';

  private static readonly LEGACY_PARCELS_HOOK: string =
    'return[4,3].includes(null===Y||void 0===Y?void 0:Y.pick_up_mode)?';
  private static readonly LEGACY_PARCELS_OUTCOME: string =
    'case 3:t=e.sent,rn(!1),null!==t&&void 0!==t&&t.success?';

  static patchNumericChunk(source: string | null | undefined): string | null {
    if (source === null || source === undefined || source.length === 0) {
      return null;
    }
    const identity = PddBundleAdapter.patch('identity', source);
    if (identity !== null) {
      return identity;
    }
    return PddBundleAdapter.patch('parcels', source);
  }

  static patch(part: string, source: string | null | undefined): string | null {
    if (source === null || source === undefined || source.length === 0) {
      return null;
    }
    if (
      source.indexOf('window.HandyPddRefresh.register("' + part + '"') >= 0 ||
      source.indexOf('window.HandyPddRefresh.report("' + part + '"') >= 0
    ) {
      return null;
    }
    if (part === 'identity') {
      return PddBundleAdapter.patchIdentity(source);
    }
    if (part === 'parcels') {
      return PddBundleAdapter.patchParcels(source);
    }
    return null;
  }

  private static patchIdentity(source: string): string | null {
    const hook = PddBundleAdapter.uniqueMatch(PddBundleAdapter.IDENTITY_HOOK_SRC, source);
    const outcome = PddBundleAdapter.uniqueMatch(PddBundleAdapter.IDENTITY_OUTCOME_SRC, source);
    if (hook === null || outcome === null) {
      return null;
    }
    const reactVar = PddBundleAdapter.uniqueReactAlias(source, hook.start);
    if (reactVar === null) {
      return null;
    }
    const callback = hook.groups[2];
    const hookReplacement =
      hook.groups[1] +
      ',(0,' +
      reactVar +
      '.useEffect)((function(){return window.HandyPddRefresh?window.HandyPddRefresh.register("identity",' +
      callback +
      '):void 0}),[' +
      callback +
      '])' +
      hook.groups[3];
    const varName = outcome.groups[2];
    const outcomeReplacement =
      outcome.groups[1] +
      varName +
      '=' +
      outcome.groups[3] +
      ',window.HandyPddRefresh&&window.HandyPddRefresh.report("identity",!!' +
      varName +
      '&&!!' +
      varName +
      '.success);null!==' +
      varName +
      outcome.groups[4];

    return PddBundleAdapter.replaceBoth(
      source,
      hook.start,
      hook.end,
      hookReplacement,
      outcome.start,
      outcome.end,
      outcomeReplacement
    );
  }

  private static patchParcels(source: string): string | null {
    const meta = PddBundleAdapter.uniqueMatch(PddBundleAdapter.PARCELS_META_SRC, source);
    const ret = PddBundleAdapter.uniqueMatch(PddBundleAdapter.PARCELS_RETURN_SRC, source);
    const outcome = PddBundleAdapter.uniqueMatch(PddBundleAdapter.PARCELS_OUTCOME_SRC, source);
    if (
      meta !== null &&
      ret !== null &&
      outcome !== null &&
      meta.end < ret.start &&
      ret.start - meta.end < 30000
    ) {
      const reactVar = meta.groups[1];
      const refreshFn = meta.groups[2];
      const hookReplacement =
        '(0,' +
        reactVar +
        '.useEffect)((function(){return window.HandyPddRefresh?window.HandyPddRefresh.register("parcels",' +
        refreshFn +
        '):void 0}),[' +
        refreshFn +
        ']);' +
        ret.full;
      const varName = outcome.groups[2];
      const outcomeReplacement =
        outcome.groups[1] +
        varName +
        '=' +
        outcome.groups[3] +
        ',window.HandyPddRefresh&&window.HandyPddRefresh.report("parcels",!!' +
        varName +
        '&&!!' +
        varName +
        '.success),null===' +
        varName +
        outcome.groups[4];

      return PddBundleAdapter.replaceBoth(
        source,
        ret.start,
        ret.end,
        hookReplacement,
        outcome.start,
        outcome.end,
        outcomeReplacement
      );
    }

    if (
      PddBundleAdapter.unique(source, PddBundleAdapter.LEGACY_PARCELS_HOOK) &&
      PddBundleAdapter.unique(source, PddBundleAdapter.LEGACY_PARCELS_OUTCOME)
    ) {
      const hookReplacement =
        '(0,c.useEffect)((function(){return window.HandyPddRefresh?window.HandyPddRefresh.register("parcels",function(){return kn(!0)}):void 0}),[kn]);' +
        PddBundleAdapter.LEGACY_PARCELS_HOOK;
      const outcomeReplacement =
        'case 3:t=e.sent,window.HandyPddRefresh&&window.HandyPddRefresh.report("parcels",!!t&&!!t.success),rn(!1),null!==t&&void 0!==t&&t.success?';
      return source
        .replace(PddBundleAdapter.LEGACY_PARCELS_HOOK, hookReplacement)
        .replace(PddBundleAdapter.LEGACY_PARCELS_OUTCOME, outcomeReplacement);
    }
    return null;
  }

  private static uniqueReactAlias(source: string, beforeIndex: number): string | null {
    const start = Math.max(0, beforeIndex - 12000);
    const slice = source.slice(start, beforeIndex);
    const re = new RegExp(PddBundleAdapter.REACT_HOOK_ALIAS_SRC, 'g');
    let found: string | null = null;
    let m: RegExpExecArray | null = re.exec(slice);
    while (m !== null) {
      const candidate = m[1];
      if (found === null) {
        found = candidate;
      } else if (found !== candidate) {
        return null;
      }
      m = re.exec(slice);
    }
    return found;
  }

  private static uniqueMatch(patternSource: string, source: string): RegexMatchSpan | null {
    const re = new RegExp(patternSource, 'g');
    const first = re.exec(source);
    if (first === null) {
      return null;
    }
    const start = first.index;
    const full = first[0];
    const end = start + full.length;
    if (re.exec(source) !== null) {
      return null;
    }
    const groups: string[] = [];
    for (let i = 0; i < first.length; i++) {
      groups.push(first[i] ?? '');
    }
    return {
      full: full,
      groups: groups,
      start: start,
      end: end
    };
  }

  private static replaceBoth(
    source: string,
    s1: number,
    e1: number,
    r1: string,
    s2: number,
    e2: number,
    r2: string
  ): string {
    if (s1 > s2) {
      return PddBundleAdapter.replaceBoth(source, s2, e2, r2, s1, e1, r1);
    }
    return source.slice(0, s1) + r1 + source.slice(e1, s2) + r2 + source.slice(e2);
  }

  private static unique(source: string, target: string): boolean {
    const index = source.indexOf(target);
    return index >= 0 && source.indexOf(target, index + target.length) < 0;
  }
}
