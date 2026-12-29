import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/wallet_service.dart';
import '../services/node_service.dart';
import '../services/ble_service.dart';
import 'core_event.dart';
import 'core_state.dart';

class CoreBloc extends Bloc<CoreEvent, CoreState> {
  final WalletService walletService;
  final NodeService   nodeService;
  final BleService    bleService;

  CoreBloc({
    required this.walletService,
    required this.nodeService,
    required this.bleService,
  }) : super(const CoreState()) {
    on<AppStarted>     (_onStarted);
    on<NodeConnected>  (_onNodeConnected);
    on<NodeDisconnected>(_onNodeDisconnected);
    on<NodeRemoved>    (_onNodeRemoved);
    on<WalletImported>(_onWalletImported);
    on<GuestStarted>(_onGuest);
  }

  /// Gość: wszedł bez noda i bez konta (test internetu, instalator). Zostaje w środku także
  /// po restarcie; konto powstaje dopiero, gdy doda node albo włączy funkcję, która go wymaga.
  static const _guestKey = 'guest_mode';
  static Future<bool> _isGuest() async {
    try { return (await SharedPreferences.getInstance()).getBool(_guestKey) ?? false; } catch (_) { return false; }
  }

  Future<void> _onGuest(GuestStarted e, Emitter<CoreState> emit) async {
    try { await (await SharedPreferences.getInstance()).setBool(_guestKey, true); } catch (_) {}
    emit(state.copyWith(phase: AppPhase.ready));
  }

  // Portfel NIE jest tworzony przy starcie — powstaje/odzyskiwany przy dodaniu
  // noda. welcome = brak nodów; ready = ≥1 node (portfel wtedy już istnieje).
  Future<void> _onStarted(AppStarted e, Emitter<CoreState> emit) async {
    final wallet = await walletService.exists()
        ? await walletService.load() : null;
    final node = await nodeService.loadSaved(bleService: bleService);
    // W srodku jestes gdy masz WALLET albo lokalny node — sam wallet wystarcza
    // (widok mapy, Twoje nody z BE po wallecie, portfel). Welcome tylko gdy nic.
    final guest = node == null && wallet == null && await _isGuest();
    emit(state.copyWith(
        phase: (node == null && wallet == null && !guest) ? AppPhase.welcome : AppPhase.ready,
        wallet: wallet));
  }

  // Po dodaniu noda portfel już istnieje (utworzony/odzyskany w setupie) — wczytaj
  Future<void> _onNodeConnected(NodeConnected e, Emitter<CoreState> emit) async {
    final wallet = await walletService.load();
    emit(state.copyWith(phase: AppPhase.ready, wallet: wallet));
  }

  Future<void> _onNodeDisconnected(NodeDisconnected e, Emitter<CoreState> emit) async {
    await nodeService.disconnect();
    emit(state.copyWith(phase: await _isGuest() ? AppPhase.ready : AppPhase.welcome));
  }

  Future<void> _onWalletImported(WalletImported e, Emitter<CoreState> emit) async {
    emit(state.copyWith(phase: AppPhase.ready, wallet: await walletService.load()));
  }

  Future<void> _onNodeRemoved(NodeRemoved e, Emitter<CoreState> emit) async {
    await nodeService.removeNode(e.deviceId);
    final hasWallet = await walletService.exists();
    emit(state.copyWith(
        phase: (nodeService.nodes.isEmpty && !hasWallet && !await _isGuest()) ? AppPhase.welcome : AppPhase.ready));
  }
}
