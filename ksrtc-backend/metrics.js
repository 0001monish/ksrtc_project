const client = require("@prometheus-io/client");

// Collect Node.js default metrics
client.collectDefaultMetrics();

// Count HTTP requests
const httpRequestsTotal = new client.Counter({
  name: "ksrtc_http_requests_total",
  help: "Total number of HTTP requests",
  labelNames: ["method", "route", "status_code"],
});

// Measure HTTP request duration
const httpRequestDuration = new client.Histogram({
  name: "ksrtc_http_request_duration_seconds",
  help: "HTTP request duration in seconds",
  labelNames: ["method", "route", "status_code"],
  buckets: [0.1, 0.3, 0.5, 1, 2, 5],
});

// Express middleware
function metricsMiddleware(req, res, next) {
  if (req.path === "/metrics") {
    return next();
  }

  const end = httpRequestDuration.startTimer();

  res.on("finish", () => {
    const route = req.route
      ? `${req.baseUrl || ""}${req.route.path}`
      : "unmatched";

    const labels = {
      method: req.method,
      route,
      status_code: String(res.statusCode),
    };

    httpRequestsTotal.inc(labels);
    end(labels);
  });

  next();
}

module.exports = {
  register: client.register,
  metricsMiddleware,
};
//result1