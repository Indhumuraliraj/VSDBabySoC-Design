import pandas as pd
import matplotlib.pyplot as plt
import os

# Read STA comparison data
df = pd.read_csv("sta_comparison.csv")

# Convert timing columns to numeric values
metrics = [
    ("ref_setup", "custom_setup", "Worst Setup Slack", "Slack (ns)"),
    ("ref_hold", "custom_hold", "Worst Hold Slack", "Slack (ns)"),
    ("ref_wns", "custom_wns", "Worst Negative Slack (WNS)", "WNS (ns)"),
    ("ref_tns", "custom_tns", "Total Negative Slack (TNS)", "TNS (ns)")
]

os.makedirs("sta_graphs", exist_ok=True)

for ref_col, custom_col, title, ylabel in metrics:

    # Skip rows where either result is missing
    plot_data = df.dropna(subset=[ref_col, custom_col])

    plt.figure(figsize=(13, 6))

    plt.plot(
        plot_data["corner"],
        plot_data[ref_col],
        marker="o",
        linewidth=2,
        label="Reference STA"
    )

    plt.plot(
        plot_data["corner"],
        plot_data[custom_col],
        marker="s",
        linewidth=2,
        label="Custom STA"
    )

    plt.title(title + " – Reference vs Custom")
    plt.xlabel("PVT Corner")
    plt.ylabel(ylabel)

    plt.xticks(rotation=45, ha="right")
    plt.grid(True)
    plt.legend()
    plt.tight_layout()

    filename = title.lower().replace(" ", "_") + ".png"
    plt.savefig("sta_graphs/" + filename, dpi=300)
    plt.show()

    plt.close()

print("All four STA comparison graphs generated.")
