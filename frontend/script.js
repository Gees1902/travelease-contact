const API_URL = "https://12d3mps356.execute-api.us-east-1.amazonaws.com/lab/contact";

const form = document.getElementById("contact-form");
const submitButton = document.getElementById("submit-button");
const statusMessage = document.getElementById("form-status");

let submitting = false;

form.addEventListener("submit", async (event) => {
  event.preventDefault();

  if (submitting || !form.reportValidity()) {
    return;
  }

  const data = new FormData(form);

  const inquiry = {
    name: String(data.get("name") ?? "").trim(),
    email: String(data.get("email") ?? "").trim(),
    message: String(data.get("message") ?? "").trim(),
    website: String(data.get("website") ?? "").trim(),
  };

  if (inquiry.name.length < 2 || inquiry.message.length < 10) {
    statusMessage.className = "error";
    statusMessage.textContent =
      "Enter a name of at least 2 characters and a message of at least 10 characters.";
    return;
  }

  if (!API_URL.startsWith("https://")) {
    statusMessage.className = "error";
    statusMessage.textContent =
      "The contact service is not configured yet.";
    return;
  }

  submitting = true;
  submitButton.disabled = true;
  submitButton.textContent = "Sending…";
  form.setAttribute("aria-busy", "true");
  statusMessage.className = "";
  statusMessage.textContent = "Submitting your inquiry…";

  try {
    const response = await fetch(API_URL, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
      },
      body: JSON.stringify(inquiry),
    });

    const result = await response.json().catch(() => ({}));

    if (!response.ok) {
      statusMessage.className = "error";
      statusMessage.textContent =
        response.status === 429
          ? "Too many requests. Please wait a moment before trying again."
          : result.message ??
            "We could not confirm your submission. Please try again later.";
      return;
    }

    if (typeof result.inquiryId !== "string" || !result.inquiryId) {
      throw new Error("Missing inquiry reference.");
    }

    statusMessage.className = "success";
    statusMessage.textContent =
      `Your inquiry has been received. Your reference: ${result.inquiryId}`;
    form.reset();
  } catch {
    statusMessage.className = "error";
    statusMessage.textContent =
      "We could not confirm whether your inquiry was received. " +
      "Check your email before submitting again to avoid duplicates.";
  } finally {
    submitting = false;
    submitButton.disabled = false;
    submitButton.textContent = "Send inquiry";
    form.removeAttribute("aria-busy");
  }
});