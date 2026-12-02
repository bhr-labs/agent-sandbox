const facts = [
    "Local AI models let you run powerful AI entirely on your own device — no cloud needed.",
    "You can run a multimodal AI that sees images and understands text on a laptop today.",
    "Local AI means your data never leaves your computer — full privacy, full control.",
    "Open-source AI models are getting so good that most people can run them at home.",
    "You don't need a supercomputer to experiment with AI — a modern laptop is enough.",
    "Local AI lets you customize every detail of the model, from weights to behavior.",
    "The best part of local AI? You own the tool. No subscriptions, no servers.",
    "Local AI is the quiet revolution — making powerful tech accessible to everyone.",
    "With tools like Ollama and llama.cpp, running AI locally just got a whole lot easier.",
    "Local AI isn't just about privacy — it's about freedom from corporate control."
];

const messageEl = document.getElementById('message');

function showRandomFact() {
    const index = Math.floor(Math.random() * facts.length);
    messageEl.textContent = facts[index];
}

// Initial display
showRandomFact();

// Rotate every 5 seconds
setInterval(showRandomFact, 5000);
