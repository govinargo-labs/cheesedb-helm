# cheesedb-ui chart

Runs [cheesedb-ui](https://github.com/govinargo-labs/cheesedb-ui), a web page for trying a cheesedb server by hand: browse records, add lots, memories and summaries, create scopes, preview and confirm recalls, expire, compact, verify and manage indexes. It is its own service with its own chart: one Deployment (one pod) and a Service on port 7800. It calls the server over TLS like any other client and holds no data of its own.

The usual way is the `cheesedb` chart, which installs the server and this UI together and connects them:

```sh
helm install mem ./charts/cheesedb -n cheesedb --create-namespace
```

On its own, for a server installed separately (for example with `charts/cheesedb-server`):

```sh
helm install ui ./charts/cheesedb-ui -n cheesedb \
  --set server.url=https://mem-server.cheesedb.svc:7700 \
  --set server.caSecret=mem-server-tls \
  --set adminToken.existingSecret=mem-server-admin
kubectl get secret -n cheesedb ui-cheesedb-ui -o jsonpath='{.data.password}' | base64 -d
kubectl port-forward -n cheesedb svc/ui-cheesedb-ui 7800:7800   # then open http://127.0.0.1:7800
```

| Value | What for |
|---|---|
| `server.url` | the server's HTTPS address (required on its own) |
| `server.part`, `adminToken.fromRelease` | set by the `cheesedb` chart: the address, certificate and admin token come from its server part |
| `server.caSecret`, `server.caSecretKey` | the Secret and key holding the certificate to trust (required; only that key is mounted) |
| `password.existingSecret` | your Secret with the login password under `password`; empty: the chart makes a random one and keeps it on upgrades |
| `agent.name`, `agent.existingSecret` | an agent to start with: a Secret holding its token under `token` |
| `adminToken.existingSecret`, `adminToken.key` | a Secret with the server's admin token, to create agents in the UI |
| `persistence.enabled`, `persistence.size` | the volume for the UI's state file (agent tokens) |
| `chat.allowHTTP` | testing only: let the chat use model and embedding endpoints over plain http, e.g. `http://host.docker.internal:8001/v1` for a model on your laptop under kind |
| `networkPolicy.enabled` / `networkPolicy.from` | on by default with no peers: no pod can connect, `kubectl port-forward` still works; list an ingress controller in `from` to let it in |
| `tls.existingSecret` | a `kubernetes.io/tls` Secret: the UI then serves HTTPS |

Things to know:
- Tokens stay in the UI pod; the browser never receives one. The tokens of agents created in the UI are kept in a small volume (`persistence.enabled`, on by default; the claim is kept on uninstall), so they survive a restart. With persistence off they live in the pod's memory only.
- Anyone with the password can read, write and recall for every agent the UI holds. There are no users or roles.
- Without `tls.existingSecret` the UI serves plain HTTP inside the cluster: reach it with `kubectl port-forward`, never through a LoadBalancer or an Ingress without TLS.
- With `networkPolicy.enabled` on the cheesedb release, add this pod to its `networkPolicy.from` (the install notes print the selector).
- The chat page uses the server's MCP tools at `/mcp` over HTTPS with the agent's token, so the server needs `--mcp` (cheesedb 0.7.0 or later; the umbrella chart turns it on). Search works when you give the chat an embedding model: the UI adds it, since the server never calls a model.
- The image `ghcr.io/govinargo-labs/cheesedb-ui` is published with each UI release and signed; to run your own build, set `image.repository`, `image.tag` and `image.pullPolicy=Never` on a local cluster.
