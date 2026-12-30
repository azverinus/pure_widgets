import 'package:flutter/widgets.dart';

// A control and its detector can share a node. Keep one pending handoff on
// that node until Focus has applied the new host's focusability and parent.
// The owner is the State that started it: when controls exchange nodes, the
// node's former host must not cancel the new host's handoff.
final _pending = Expando<({Object owner, FocusNode fallback})>();

FocusNode _target() {
  FocusNode node = FocusManager.instance.rootScope;
  while (node is FocusScopeNode && node.focusedChild != null) {
    node = node.focusedChild!;
  }
  return node;
}

void beginFocusHandoff(FocusNode previous, FocusNode next, {required Object owner}) {
  if (!previous.hasPrimaryFocus || !identical(_target(), previous)) {
    return;
  }
  // Select detach's fallback once, even if both the control and its
  // detector observe the swap. Scope history updates synchronously.
  previous.unfocus(disposition: UnfocusDisposition.previouslyFocusedChild);
  // A fresh node can queue the request directly. Flutter applies it on
  // reparent, before post-frame requests (even to the history fallback).
  if (next.parent == null && next.canRequestFocus) {
    next.requestFocus();
    return;
  }
  // A reused node may still belong to another host or be disabled until
  // Focus rebuilds. Only transfer if no newer target has replaced fallback.
  _pending[next] = (owner: owner, fallback: _target());
}

void finishFocusHandoff(FocusNode node) {
  final fallback = _pending[node]?.fallback;
  if (fallback == null) {
    return;
  }
  _pending[node] = null;
  if (node.parent != null && identical(_target(), fallback)) {
    node.requestFocus();
  }
}

void cancelFocusHandoff(FocusNode node, {required Object owner}) {
  if (identical(_pending[node]?.owner, owner)) {
    _pending[node] = null;
  }
}
