// E2E テストエントリポイント。
//
// 実行方法（接続デバイスまたはエミュレータが必要）:
//   flutter test integration_test/app_test.dart \
//     --dart-define=GRAPHQL_URL=http://localhost:4001/graphql
//
// または melos 経由:
//   dart run melos run test:e2e
//
// 前提:
//   bash scripts/e2e-setup.sh を先に実行して E2E バックエンドを起動しておく。

import 'scenarios/plan_list_detail_test.dart' as plan_list_detail;
import 'scenarios/login_booking_test.dart' as login_booking;
import 'scenarios/favorites_test.dart' as favorites;

void main() {
  plan_list_detail.main();
  login_booking.main();
  favorites.main();
}
