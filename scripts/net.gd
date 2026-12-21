class_name Net
extends RefCounted
## Online co-op: one player HOSTS (plays normally), a friend JOINS from another
## computer and controls the sister. The host simulates everything; the guest sends
## inputs and receives snapshots (see NetSession).  Works on LAN, or over the
## internet with a forwarded UDP port / a VPN such as Tailscale.

const PORT := 24565

static var mode := "off"        # off | host | client
static var status := ""
static var peer_id := 0          # host: the guest's peer id
static var guest_connected := false
static var cli_done := false      # dev: --host / --join only on the first scene


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func local_address() -> String:
	var best := ""
	for a in IP.get_local_addresses():
		if a.find(":") >= 0 or a.begins_with("127.") or a.begins_with("169.254."):
			continue
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."):
			return a
		best = a
	return best if best != "" else "127.0.0.1"


static func host() -> void:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, 1)
	if err != OK:
		status = "Could not host (error %d). Is port %d already in use?" % [err, PORT]
		return
	_tree().get_multiplayer().multiplayer_peer = peer
	mode = "host"
	guest_connected = false
	status = "HOSTING.  Tell your friend to press JOIN and type:\n%s\n(same Wi-Fi/LAN; over the internet forward UDP %d or use Tailscale/Radmin VPN)\nWaiting for your friend..." % [local_address(), PORT]


static func join(address: String) -> void:
	leave()
	var addr := address.strip_edges()
	var port := PORT
	if addr.find(":") >= 0:
		var parts := addr.split(":")
		addr = parts[0]
		port = int(parts[1])
	if addr == "":
		status = "Type the host's address first."
		return
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(addr, port)
	if err != OK:
		status = "Could not connect (error %d)." % err
		return
	_tree().get_multiplayer().multiplayer_peer = peer
	mode = "joining"
	status = "Connecting to %s:%d ..." % [addr, port]


static func leave() -> void:
	var mp := _tree().get_multiplayer()
	if mp.multiplayer_peer != null and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		mp.multiplayer_peer.close()
		mp.multiplayer_peer = null
	var was := mode
	mode = "off"
	guest_connected = false
	peer_id = 0
	status = ""
	if was == "client":
		Loadout.autostart = false
		_tree().reload_current_scene()


static func status_text() -> String:
	if mode == "off" and status == "":
		return "Not connected.  INVITE (HOST) to start a game and send your address to a friend - or type a friend's address and press JOIN."
	return status
