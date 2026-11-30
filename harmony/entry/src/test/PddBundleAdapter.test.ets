import { describe, expect, it } from '@ohos/hypium';
import { PddBundleAdapter } from '../main/ets/common/PddBundleAdapter';

interface FixtureCase {
  readonly part: string;
  readonly source: string;
}

export default function pddBundleAdapterTest(): void {
  describe('PddBundleAdapterSuite', () => {
    it('patches_2026_11_22_and_legacy_chunks_with_fail_closed_safety', 0, () => {
      const identity =
        'var _i=(0,c.useCallback)(fn,[]);entry_source:Z.idcode_entry_source||"APP"});case 2:null!==(e=i.sent)&&void 0!==e&&e.success?ok():bad();(0,b.p)((function(){_i()})),(0,F.jsxs)("div",{className:K()["identification-code-container"]});';
      const legacyIdentity =
        'var pi=(0,_.useCallback)(fn,[]);entry_source:O.idcode_entry_source||"APP"});case 2:null!==(e=i.sent)&&void 0!==e&&e.success?ok():bad();(0,w.p)((function(){pi()})),(0,R.jsxs)("div",{className:V()["identification-code-container"]});';
      const parcels =
        'queryStationPackageInfo({station_code:s});case 8:if(null===(d=e.sent)||void 0===d||!d.success){fail();}Q=function(){return{refreshing:i,refreshPage:(0,t.useCallback)(fn,[e])}}(),T=Q.refreshing,O=Q.refreshPage;return[4,3].includes(null===v||void 0===v?void 0:v.pick_up_mode)?yes():no();';
      const legacyParcels =
        'case 3:t=e.sent,rn(!1),null!==t&&void 0!==t&&t.success?ok():bad();return[4,3].includes(null===Y||void 0===Y?void 0:Y.pick_up_mode)?yes():no();';

      const cases: FixtureCase[] = [
        { part: 'identity', source: identity },
        { part: 'identity', source: legacyIdentity },
        { part: 'parcels', source: parcels },
        { part: 'parcels', source: legacyParcels }
      ];

      for (let i = 0; i < cases.length; i++) {
        const part = cases[i].part;
        const original = cases[i].source;
        const result = PddBundleAdapter.patch(part, original);
        expect(result !== null).assertTrue();
        if (result !== null) {
          expect(result.indexOf('register("' + part + '"') >= 0).assertTrue();
          expect(result.indexOf('report("' + part + '"') >= 0).assertTrue();
          expect(PddBundleAdapter.patch(part, result) === null).assertTrue();
          expect(PddBundleAdapter.patchNumericChunk(original)).assertEqual(result);
        }
        expect(PddBundleAdapter.patch(part, original + original) === null).assertTrue();
        expect(PddBundleAdapter.patch(part, 'changed-component') === null).assertTrue();
      }

      expect(PddBundleAdapter.patchNumericChunk('other-chunk-content') === null).assertTrue();
      expect(PddBundleAdapter.patch('other', identity) === null).assertTrue();
    });
  });
}
