/// E1-A application accounting contracts — typed commands / read models.
///
/// Real consumers: `repository_phase_a2_app_v2.dart`, financial reports hub,
/// and `test/accounting/zar_e1a_application_contracts_test.dart`.
library;

export 'zar_authoritative_report.dart';
export 'zar_financial_authority.dart';
export 'zar_financial_commands.dart';
export 'zar_financial_permission_gate.dart';
export 'zar_financial_presentation_adapters.dart';
export 'zar_financial_queries.dart';
export 'zar_melted_five_path_queries.dart';
export 'zar_fx_five_path_queries.dart';
export 'zar_fx_quick_add_consideration.dart';
export 'zar_fx_quick_add_submission.dart';
export 'zar_fx_production_consumers.dart';
export 'zar_coin_five_path_queries.dart';
export 'zar_coin_production_consumers.dart';
export 'zar_coin_quick_add_submission.dart';
export 'zar_silver_five_path_queries.dart';
export 'zar_silver_production_consumers.dart';
export 'zar_silver_quick_add_submission.dart';
export 'zar_jewelry_five_path_queries.dart';
export 'zar_jewelry_production_consumers.dart';
export 'zar_jewelry_quick_add_submission.dart';
export 'zar_manufactured_quick_add_submission.dart';
export 'zar_e2h_bank_pos_check_queries.dart';
export 'zar_tx16_five_path_queries.dart';
export 'zar_melted_quick_add_submission.dart';
export 'zar_financial_read_models.dart';
export '../industry/zar_industry_configuration_commands.dart';
export '../industry/zar_local_industry_trading_authority.dart';
